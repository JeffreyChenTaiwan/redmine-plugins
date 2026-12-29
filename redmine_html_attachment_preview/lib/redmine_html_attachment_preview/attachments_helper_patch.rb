module RedmineHtmlAttachmentPreview
  module AttachmentsHelperPatch
    def render_file_content(attachment, content)
      return super unless /\.html?\z/i.match?(attachment.filename.to_s)

      siblings = html_attachment_preview_siblings(attachment)
      render :partial => 'html_attachment_preview/preview', :locals => {
        :attachment => attachment,
        :content => content,
        :preview_document => HtmlDocument.prepare(
          content, :siblings => siblings, :current => attachment.filename
        ),
        # Lets a click (never a script) leave the frame for a linked attachment.
        :sandbox => siblings.empty? ? '' : 'allow-top-navigation-by-user-activation'
      }
    end

    private

    # Later uploads win when several attachments share a filename.
    def html_attachment_preview_siblings(attachment)
      container = attachment.container
      return {} unless container.respond_to?(:attachments)

      others = container.attachments.to_a.reject { |item| item.id == attachment.id }
      others.select(&:visible?).sort_by(&:id).to_h do |item|
        [item.filename, named_attachment_url(item, item.filename)]
      end
    end
  end
end
