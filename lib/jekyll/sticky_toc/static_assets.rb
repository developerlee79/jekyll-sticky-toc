# frozen_string_literal: true

module Jekyll
  module StickyToc
    class StaticAssets < Jekyll::Generator
      safe true

      GEM_ROOT = File.expand_path("../../..", __dir__)
      DIR = "assets"
      CSS = "jekyll-sticky-toc.css"
      JS = "jekyll-sticky-toc.js"

      def self.url(site, name)
        "#{site.baseurl.to_s.chomp('/')}/#{DIR}/#{name}?v=#{VERSION}"
      end

      def generate(site)
        [CSS, JS].each do |name|
          site.static_files << Jekyll::StaticFile.new(site, GEM_ROOT, DIR, name)
        end
      end
    end
  end
end
