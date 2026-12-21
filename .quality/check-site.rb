# frozen_string_literal: true

# Run from the root of the site. No changes to _site or a running preview.
require "nokogiri"
require "pathname"
require "tmpdir"
require "uri"
require "yaml"
require "rbconfig"

def resolve_link(href, current, origin, prefix)
  return if href.empty? || href.start_with?("//")
  uri = URI.parse(href)
  return if uri.scheme && !%w[http https].include?(uri.scheme)
  return if uri.host && uri.host != origin.host

  path = uri.path.to_s
  if path.empty? && !uri.host
    file = current
  else
    path = "/" if path.empty?
    if path.start_with?("/")
      path = path.delete_prefix(prefix) if !prefix.empty? && (path == prefix || path.start_with?(prefix + "/"))
    else
      path = "/" + File.dirname(current) + "/" + path
    end
    file = Pathname.new(URI::DEFAULT_PARSER.unescape(path)).cleanpath.to_s.delete_prefix("/")
  end
  [file, URI::DEFAULT_PARSER.unescape(uri.fragment.to_s)]
end

ENV["JEKYLL_ENV"] = "production"
config = YAML.safe_load_file("_config.yml", aliases: true)
origin = URI.parse(config.fetch("url"))
prefix = config["baseurl"].to_s.delete_suffix("/")
# Missing keys in Liquid can render as empty text instead of failing the build.
papers = YAML.safe_load_file("_data/publications.yml", aliases: true).fetch("main")
abort "publications.yml: main must be a list" unless papers.is_a?(Array)
seen = {}
papers.each_with_index do |paper, i|
  label = "_data/publications.yml: entry #{i + 1}"
  abort "#{label}: expected a mapping" unless paper.is_a?(Hash)
  %w[title authors journal year doi].each do |key|
    abort "#{label}: missing #{key}" if paper[key].to_s.strip.empty?
  end
  abort "#{label}: expected a four-digit year" unless paper["year"].to_s.match?(/\A\d{4}\z/)
  doi = paper["doi"].to_s.strip.downcase
  abort "#{label}: expected a bare DOI (10.…/…)" unless doi.match?(%r{\A10\.\d{4,9}/\S+\z})
  abort "#{label}: duplicate DOI (entry #{seen[doi]})" if seen.key?(doi)
  seen[doi] = i + 1
  links = paper.fetch("links", [])
  abort "#{label}: links must be a list" unless links.is_a?(Array)
  links.each do |link|
    unless link.is_a?(Hash) && %w[label url].all? { |key| !link[key].to_s.strip.empty? }
      abort "#{label}: each link needs a label and a URL"
    end
  end
end

Dir.mktmpdir("oscar-site-") do |dir|
  abort "Jekyll build failed." unless system(
    RbConfig.ruby, Gem.bin_path("jekyll", "jekyll"), "build", "--strict_front_matter",
    "--config", ".quality/offline.yml,_config.yml", "--destination", dir
  )
  root = Pathname.new(dir)
  pages = Dir.glob("**/*.html", base: dir)
  abort "Missing index.html" unless pages.include?("index.html")
  abort "HTML validation failed." unless system(
    ".quality/node_modules/.bin/html-validate", "--config", ".quality/htmlvalidate.json",
    *pages.map { |page| root.join(page).to_s }
  )

  docs = pages.to_h { |page| [page, Nokogiri::HTML5.parse(root.join(page).read)] }
  anchors = docs.transform_values { |doc| doc.css("[id]").map { |el| el["id"] } + doc.css("a[name]").map { |a| a["name"] } }
  errors = []
  docs.each do |page, doc|
    doc.css("[href], [src], [poster]").each do |element|
      %w[href src poster].each do |attribute|
        next unless element.key?(attribute)
        url = element[attribute].strip
        source = "#{page}:#{element.line} #{attribute}=#{url.inspect}"
        begin
          target, fragment = resolve_link(url, page, origin, prefix)
          next unless target
          target = File.join(target, "index.html").delete_prefix("/") if root.join(target).directory?
          unless root.join(target).file?
            errors << "#{source} missing file: #{target}"
            next
          end
          if anchors.key?(target) && !fragment.empty? && !anchors[target].include?(fragment)
            errors << "#{source} missing anchor in #{target}"
          end
        rescue URI::InvalidURIError, ArgumentError => e
          errors << "#{source} #{e.message}"
        end
      end
    end
  end
  abort errors.uniq.join("\n") unless errors.empty?
  puts "OK: #{papers.length} publication(s), #{pages.length} HTML page(s); local links, fragments and assets checked."
end
