# lib/tasks/seed_gem_docs.rake
namespace :seed do
  GEMS_TO_SEED = %w[
    sidekiq
    dotenv
    aws-sdk-s3
    carrierwave
    stripe
    good_job
    faker
    pundit
    devise
    rails
  ]

  desc "Fetch and seed Ruby gem documentation"
  task gem_docs: :environment do
    require "net/http"
    require "uri"
    require "json"

    GEMS_TO_SEED.each do |gem_name|
      puts "Fetching #{gem_name}..."

      info = fetch_gem_info(gem_name)
      next unless info

      begin
        Documentation.create_or_find_by!(gem_name: gem_name) do |doc|
          doc.title = info["name"] || gem_name
          doc.content = info["description"] || info["summary"] || "Documentation for #{gem_name}"
          doc.code_examples = ""
        end

        puts "  ✓ Seeded #{gem_name}"
      rescue ActiveRecord::RecordInvalid => e
        puts "  ✗ Failed to seed #{gem_name}: #{e.message}"
      end
    end

    puts "\nDone! Seeded #{Documentation.count} documentation entries."
  end

  desc "Clear all documentation"
  task clear_docs: :environment do
    Documentation.delete_all
    puts "Cleared all documentation."
  end

  def fetch_gem_info(gem_name)
    uri = URI("https://rubygems.org/api/v1/gems/#{gem_name}.json")

    response = Net::HTTP.get_response(uri)
    return nil unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  rescue StandardError => e
    puts "  ✗ Failed to fetch #{gem_name}: #{e.message}"
    nil
  end
end
