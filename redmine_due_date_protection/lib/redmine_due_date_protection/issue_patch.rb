module RedmineDueDateProtection
  # Enforced on the model so the edit form, bulk edit and the REST API are all covered.
  module IssuePatch
    def self.prepended(base)
      base.validate :validate_due_date_protection
    end

    # Redmine moves a following issue itself when the issue it follows changes.
    # That is not an edit of this issue by the current user, so let it through.
    def reschedule_on!(*args)
      previous = @due_date_protection_skipped
      @due_date_protection_skipped = true
      super
    ensure
      @due_date_protection_skipped = previous
    end

    # Whether the user may change or clear a due date that is already set.
    def due_date_modifiable_by?(user)
      settings = Setting.plugin_redmine_due_date_protection || {}
      return true unless settings['protection_enabled'] == '1'
      return false if user.nil?

      project_config = (settings['project_settings'] || {})[project_id.to_s] || {}
      user_ids = Array(settings['global_authorized_users']) + Array(project_config['authorized_users'])
      group_ids = Array(settings['global_authorized_groups']) + Array(project_config['authorized_groups'])
      return true if user_ids.map(&:to_i).include?(user.id)
      return true if (group_ids.map(&:to_i) & user.group_ids).any?

      # Check the roles themselves: allowed_to? would let every administrator through.
      !project.nil? && user.roles_for_project(project).any? { |role| role.has_permission?(:modify_due_date) }
    end

    private

    def validate_due_date_protection
      return if new_record? || @due_date_protection_skipped
      return unless due_date_changed? && due_date_was.present?
      # The tracker has no due date field, so Redmine clears the value itself.
      return if tracker && tracker.disabled_core_fields.include?('due_date')
      return if due_date_modifiable_by?(User.current)

      errors.add(:base, ::I18n.t(:error_due_date_modification_not_permitted))
    end
  end
end
