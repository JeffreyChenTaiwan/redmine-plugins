require 'nokogiri'

module RedmineHtmlAttachmentPreview
  module HtmlDocument
    CONTENT_SECURITY_POLICY = "default-src 'none'; style-src 'unsafe-inline' https: http:; " \
                              "img-src data: https: http:; font-src data: https: http:; " \
                              "script-src 'none'; connect-src 'none'; frame-src 'none'; " \
                              "object-src 'none'; form-action 'none'; base-uri about:".freeze

    # siblings maps attachment filenames in the same container to absolute URLs.
    def self.prepare(content, siblings: {}, current: nil)
      html = Redmine::CodesetUtil.to_utf8_by_setting(content)
      document = Nokogiri::HTML::Document.parse(html, nil, 'UTF-8')
      document.add_child(Nokogiri::XML::Node.new('html', document)) unless document.root
      head = document.at_css('head')
      unless head
        head = Nokogiri::XML::Node.new('head', document)
        document.root.prepend_child(head)
      end

      # Keep fragment links inside srcdoc rather than loading Redmine in the frame.
      document.css('base').remove
      document.css('meta[http-equiv]').each do |node|
        node.remove if node['http-equiv'].to_s.casecmp('refresh').zero?
      end

      rewrite_sibling_links(document, siblings, current)

      base = Nokogiri::XML::Node.new('base', document)
      base['href'] = 'about:srcdoc'
      head.prepend_child(base)

      referrer = Nokogiri::XML::Node.new('meta', document)
      referrer['name'] = 'referrer'
      referrer['content'] = 'no-referrer'
      head.prepend_child(referrer)

      policy = Nokogiri::XML::Node.new('meta', document)
      policy['http-equiv'] = 'Content-Security-Policy'
      policy['content'] = CONTENT_SECURITY_POLICY
      head.prepend_child(policy)

      document.internal_subset&.remove
      "<!DOCTYPE html>\n" + document.to_html
    end

    # Relative links cannot resolve against about:srcdoc, so point them at the
    # matching attachment page instead. Unmatched and absolute links are untouched.
    def self.rewrite_sibling_links(document, siblings, current)
      return if siblings.empty?

      document.css('a, area').each do |node|
        %w[href xlink:href].each do |attribute|
          name, fragment = relative_filename(node[attribute])
          next unless name

          if name == current
            node[attribute] = "##{fragment}"
            node.remove_attribute('target')
          elsif (url = siblings[name] || siblings.find { |key, _| key.casecmp?(name) }&.last)
            node[attribute] = fragment ? "#{url}##{fragment}" : url
            node['target'] = '_top'
          end
        end
      end
    end
    private_class_method :rewrite_sibling_links

    # Attachments are stored flat. A folder path may mean a different file with the
    # same name (review/index.html), so only links in the same folder are matched.
    def self.relative_filename(href)
      href = href.to_s.strip
      return if href.match?(%r{\A(?:[a-z][a-z0-9+.-]*:|[/\\])}i)

      path, fragment = href.split('#', 2)
      name = path.to_s.split('?', 2).first.to_s.sub(%r{\A(?:\./)+}, '')
      return if name.empty? || name.match?(%r{[/\\]})

      name = URI::DEFAULT_PARSER.unescape(name).force_encoding('UTF-8')
      return unless name.valid_encoding?

      # Same replacement as Attachment#sanitize_filename.
      [name.gsub(%r{[/?%*:|"'<>\n\r]+}, '_'), fragment]
    end
    private_class_method :relative_filename
  end
end
