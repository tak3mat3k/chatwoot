# frozen_string_literal: true

Rails.application.config.after_initialize do
  db_ready = begin
    ActiveRecord::Base.connection.table_exists?('installation_configs')
  rescue ActiveRecord::NoDatabaseError, ActiveRecord::ConnectionNotEstablished, PG::ConnectionBad
    false
  end
  next unless db_ready

  # 1. Set enterprise plan at installation level
  plan_config = InstallationConfig.find_by(name: 'INSTALLATION_PRICING_PLAN')
  plan_config&.update!(value: 'enterprise') if plan_config && plan_config.value != 'enterprise'

  quantity_config = InstallationConfig.find_by(name: 'INSTALLATION_PRICING_PLAN_QUANTITY')
  quantity_config&.update!(value: 100_000) if quantity_config && quantity_config.value != 100_000

  # 2. Set plan name on each account + 3. Enable premium feature flags
  premium_features = %w[
    disable_branding audit_logs sla custom_roles captain_integration
    csat_review_notes conversation_required_attributes advanced_assignment
    channel_voice advanced_search saml advanced_search_indexing companies
    captain_integration_v2 help_center_embedding_search
  ]

  Account.find_each do |account|
    changed = false

    if account.custom_attributes['plan_name'] != 'Enterprise'
      account.custom_attributes['plan_name'] = 'Enterprise'
      account.custom_attributes['subscribed_quantity'] = 100_000
      changed = true
    end

    premium_features.each do |feature|
      unless account.feature_enabled?(feature)
        account.send("feature_#{feature}=", true)
        changed = true
      end
    end

    account.save! if changed
  end
end
