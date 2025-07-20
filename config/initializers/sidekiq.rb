# Sidekiq configuration

# Configure Redis connection
redis_config = {
  url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"),
  network_timeout: 5
}

# Configure Sidekiq server
Sidekiq.configure_server do |config|
  config.redis = redis_config
  
  # Load scheduled jobs from sidekiq.yml
  schedule_file = Rails.root.join('config', 'sidekiq.yml')
  if File.exist?(schedule_file)
    require 'sidekiq-cron'
    
    Sidekiq::Cron::Job.load_from_hash(
      YAML.load_file(schedule_file)[:schedule] || {}
    )
  end
  
  # Configure error handling
  config.error_handlers << Proc.new do |ex, ctx_hash|
    Rails.logger.error "Sidekiq error: #{ex.class.name}: #{ex.message}"
    Rails.logger.error ex.backtrace.join("\n") if ex.backtrace
  end
  
  # Configure middleware
  config.server_middleware do |chain|
    # Add any custom middleware here
  end
end

# Configure Sidekiq client
Sidekiq.configure_client do |config|
  config.redis = redis_config
end

# Configure Active Job to use Sidekiq
Rails.application.config.active_job.queue_adapter = :sidekiq

# Set up logging (logger might be configured differently in newer versions)
# Sidekiq.logger = Rails.logger if Rails.env.development?

# Configure Sidekiq Web UI (optional)
if defined?(Sidekiq::Web)
  # Add basic authentication in production
  if Rails.env.production?
    Sidekiq::Web.use Rack::Auth::Basic do |username, password|
      # Use secure comparison to prevent timing attacks
      ActiveSupport::SecurityUtils.secure_compare(username, ENV["SIDEKIQ_USERNAME"]) &
        ActiveSupport::SecurityUtils.secure_compare(password, ENV["SIDEKIQ_PASSWORD"])
    end
  end
end