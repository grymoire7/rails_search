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
          doc.title = gem_name.capitalize
          doc.content = info["info"] || "Documentation for #{gem_name}"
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

  desc "Generate mock embeddings for all documentation"
  task generate_embeddings: :environment do
    require_relative "../../lib/blog_post_verification/fake_openai_client"

    fake_client = BlogPostVerification::FakeOpenaiClient.new
    count = 0

    Documentation.where(embedding: nil).find_each do |doc|
      # Generate a consistent mock embedding based on gem name
      # Use the gem name as a seed for reproducible embeddings
      seed = doc.gem_name.hash.abs
      rng = Random.new(seed)
      doc.embedding = Array.new(1536) { rng.rand(-0.1..0.1) }
      doc.save!
      count += 1
    end

    puts "Generated mock embeddings for #{count} documentation entries."
  end

  def fetch_gem_info(gem_name)
    uri = URI("https://rubygems.org/api/v1/gems/#{gem_name}.json")

    response = Net::HTTP.get_response(uri)
    return nil unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  rescue => e
    puts "  ✗ Failed to fetch #{gem_name}: #{e.message}"
    nil
  end
end
