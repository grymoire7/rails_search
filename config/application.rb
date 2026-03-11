require_relative "boot"

require "rails"
require "active_record/railtie"
require "action_controller/railtie"

# Require the gems listed in Gemfile
Bundler.require(*Rails.groups)

module BlogPostVerification
  class Application < Rails::Application
    config.api_only = true
    config.load_defaults 8.1

    # Enable caching for DocumentationAgent session storage
    config.cache_store = :memory_store

    # Autoload lib directory for BlogPostVerification namespace
    config.autoload_paths += %W[#{config.root}/lib]
  end
end
