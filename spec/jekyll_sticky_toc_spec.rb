# frozen_string_literal: true

require "jekyll-sticky-toc"
require "fileutils"
require "tmpdir"

RSpec.describe Jekyll::StickyToc do
  def build_page(markdown, **options)
    build_site(markdown, **options) do |dir, post|
      File.read(File.join(dir, "_site", post ? "post.html" : "page.html"))
    end
  end

  def build_site(markdown, layout: "<body>{{ content }}</body>", post: false, config: {})
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "_layouts"))
      FileUtils.mkdir_p(File.join(dir, "_posts"))
      File.write(File.join(dir, "_layouts", "default.html"), layout)
      source = post ? "_posts/2026-01-01-post.md" : "page.md"
      front_matter = post ? "layout: default" : "layout: default\ntoc: true"
      File.write(File.join(dir, source), "---\n#{front_matter}\n---\n#{markdown}")
      site_config = Jekyll.configuration(
        "source" => dir,
        "destination" => File.join(dir, "_site"),
        "quiet" => true,
        "permalink" => "/:title.html",
        "sticky_toc" => { "target_collection" => ["posts"] }
      ).merge(config)
      Jekyll::Site.new(site_config).process
      yield dir, post
    end
  end

  def toc_links(html)
    html.scan(%r{<a class="jtoc-link" href="#([^"]*)"[^>]*>(.*?)</a>})
  end

  def heading_ids(html)
    html.scan(/<h[1-6] id="([^"]*)"/).flatten
  end

  it "links every entry to an id that exists in the rendered page" do
    html = build_page("## Use `foo` here\n\n## Don't panic\n\n## **Bold**text\n")

    links = toc_links(html)

    expect(links.map(&:first)).to all(satisfy { |id| heading_ids(html).include?(id) })
    expect(links.map(&:last)).to eq(["Use foo here", "Don’t panic", "Boldtext"])
  end

  it "ignores headings that come from the layout" do
    layout = '<body><h2 id="site-nav">Overview</h2>{{ content }}</body>'
    html = build_page("## Overview\n\n## Details\n\n## Overview\n", layout: layout)

    expect(toc_links(html).map(&:first)).to eq(%w[overview details overview-1])
  end

  it "builds the toc for collection documents listed in target_collection" do
    layout = '<body><h2 id="site-nav">Overview</h2>{{ content }}</body>'
    html = build_page("## Overview\n\n## Use `foo` here\n\n## Overview\n", layout: layout, post: true)

    expect(toc_links(html).map(&:first)).to eq(%w[overview use-foo-here overview-1])
  end

  it "leaves out headings that have no id to link to" do
    html = build_page("## A\n\n<h2>Raw</h2>\n\n## B\n")

    expect(toc_links(html).map(&:first)).to eq(%w[a b])
  end

  it "builds the toc when the site is built from another working directory" do
    html = Dir.chdir(Dir.tmpdir) { build_page("## One\n\n## Two\n") }

    expect(toc_links(html).map(&:first)).to eq(%w[one two])
  end

  it "links the plugin stylesheet and script instead of inlining them" do
    html = build_page("## One\n\n## Two\n")

    expect(html).to include(%(<link rel="stylesheet" href="/assets/jekyll-sticky-toc.css?v=#{Jekyll::StickyToc::VERSION}">))
    expect(html).to include(%(<script src="/assets/jekyll-sticky-toc.js?v=#{Jekyll::StickyToc::VERSION}"></script>))
    expect(html).not_to match(/<style|<script data-jtoc-script/)
  end

  it "writes the plugin stylesheet and script into the site" do
    assets = build_site("## One\n\n## Two\n") do |dir, _post|
      %w[css js].map { |ext| File.read(File.join(dir, "_site", "assets", "jekyll-sticky-toc.#{ext}")) }
    end

    gem_assets = %w[css js].map { |ext| File.read(File.expand_path("../assets/jekyll-sticky-toc.#{ext}", __dir__)) }
    expect(assets).to eq(gem_assets)
  end

  it "prefixes asset urls with the site baseurl" do
    html = build_page("## One\n\n## Two\n", config: { "baseurl" => "/blog/" })

    expect(html).to include(%(href="/blog/assets/jekyll-sticky-toc.css?v=))
    expect(html).to include(%(src="/blog/assets/jekyll-sticky-toc.js?v=))
  end

  it "escapes heading text in toc links" do
    html = build_page("## a &lt;script&gt;alert(1)&lt;/script&gt;\n\n## b\n")

    expect(toc_links(html).first.last).to eq("a &lt;script&gt;alert(1)&lt;/script&gt;")
  end

  describe Jekyll::StickyToc::HeadingExtractor do
    subject(:extractor) { described_class.new(min_depth: 1, max_depth: 6) }

    it "reads the id attribute rather than a data-id attribute" do
      headings = extractor.extract('<h2 data-id="wrong" id="right">T</h2>')

      expect(headings.first["id"]).to eq("right")
    end

    it "decodes entities in the id so the link is not double escaped" do
      headings = extractor.extract('<h2 id="a&amp;b">T</h2>')

      expect(headings.first["id"]).to eq("a&b")
    end
  end
end
