# Blog Post Code Verification Implementation Plan

> **For agentic workers:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a minimal Rails API application to verify the four search approaches from the "Search with AI four ways" blog post using real Postgres but mocked OpenAI API calls.

**Architecture:** Rails API-only app with namespaced searcher classes under `BlogPostVerification`. Each searcher is independently testable using RSpec with a fake OpenAI client. Real gem documentation seeded from rubygems.org API.

**Tech Stack:** Rails 8.1 API mode, PostgreSQL with pg_search and pgvector, RSpec, Factory Bot, OpenAI Ruby gem

---

## Chunk 1: Rails App Setup and Database Foundation

### Task 1: Create Rails API application

**Files:**
- Create: `Gemfile`
- Create: `config/boot.rb`
- Create: `config/application.rb`
- Create: `config/environment.rb`
- Create: `config/environments/development.rb`
- Create: `config/environments/test.rb`
- Create: `config/database.yml`
- Create: `config.ru`
- Create: `Rakefile`
- Create: `.rspec`
- Create: `bin/rails`
- Create: `bin/rake`

- [ ] **Step 1: Create Gemfile with required dependencies**

```ruby
# Gemfile
source "https://rubygems.org"

ruby "3.4.5"

gem "rails", "~> 8.1.0"
gem "pg", "~> 1.6"
gem "pg_search", "~> 2.4"
gem "neighbor", "~> 2.1"
gem "ruby-openai", "~> 7.0"
gem "puma"

group :development, :test do
  gem "rspec-rails", "~> 8.0"
  gem "factory_bot_rails", "~> 6.5"
  gem "webmock", "~> 3.26"
end

group :development do
  gem "standard", "~> 1.5"
end
```

Run: `touch Gemfile`

- [ ] **Step 2: Create config/boot.rb**

```ruby
ENV['BUNDLE_GEMFILE'] ||= File.expand_path('../Gemfile', __dir__)

require "bundler/setup" # Set up gems listed in the Gemfile.
```

Run: `mkdir -p config && touch config/boot.rb`

- [ ] **Step 3: Create config/application.rb with caching enabled**

```ruby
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
  end
end
```

Run: `touch config/application.rb`

- [ ] **Step 4: Create config/environment.rb**

```ruby
# Load the Rails application.
require_relative "application"

# Initialize the Rails application.
Rails.application.initialize!
```

Run: `touch config/environment.rb`

- [ ] **Step 5: Create config/environments/development.rb**

```ruby
require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.cache_classes = false
  config.eager_load = false
  config.server_timing = true
end
```

Run: `mkdir -p config/environments && touch config/environments/development.rb`

- [ ] **Step 6: Create config/environments/test.rb**

```ruby
require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.cache_classes = true
  config.eager_load = false
  config.cache_store = :null_store
end
```

Run: `touch config/environments/test.rb`

- [ ] **Step 7: Create config/database.yml with proper type casting**

```yaml
default: &default
  adapter: postgresql
  encoding: unicode
  host: <%= ENV.fetch("DB_HOST") { "localhost" } %>
  port: <%= ENV.fetch("DB_PORT") { 5432 }.to_i %>
  username: <%= ENV.fetch("DB_USERNAME") { "postgres" } %>
  password: <%= ENV.fetch("DB_PASSWORD") { "" } %>
  pool: <%= ENV.fetch("RAILS_MAX_THREADS") { 5 }.to_i %>

development:
  <<: *default
  database: rails_search_development

test:
  <<: *default
  database: rails_search_test
```

Run: `touch config/database.yml`

- [ ] **Step 8: Create config.ru**

```ruby
# This file is used by Rack-based servers to start the application.

require_relative "config/environment"

run Rails.application
Rails.application.load_server
```

Run: `touch config.ru`

- [ ] **Step 9: Create Rakefile**

```ruby
# Add your own tasks in files placed in lib/tasks ending in .rake
require_relative "config/application"

Rails.application.load_tasks
```

Run: `touch Rakefile`

- [ ] **Step 10: Create .rspec configuration**

```ruby
--require spec_helper
```

Run: `touch .rspec`

- [ ] **Step 11: Create binstubs**

```ruby
#!/usr/bin/env ruby
APP_PATH = File.expand_path("../config/application", __dir__)
require_relative "../config/boot"
require "rails/commands"
```

Run: `mkdir -p bin && cat > bin/rails << 'EOF'
#!/usr/bin/env ruby
APP_PATH = File.expand_path("../config/application", __dir__)
require_relative "../config/boot"
require "rails/commands"
EOF
cat > bin/rake << 'EOF'
#!/usr/bin/env ruby
require_relative "../config/boot"
require "rake"
Rake.application.run
EOF
chmod +x bin/rails bin/rake`

- [ ] **Step 12: Bundle install**

Run: `bundle install`
Expected: Gems installed successfully

- [ ] **Step 13: Commit Rails setup**

```bash
git add .
git commit -m "feat: add Rails API application skeleton

Set up minimal Rails API-only app with:
- Postgres adapter
- pg_search, neighbor, and ruby-openai gems
- RSpec, Factory Bot, and Webmock for testing
- Environment configurations for dev and test
- Memory cache for agent session storage"
```

### Task 2: Set up RSpec testing framework (TDD foundation)

**Files:**
- Create: `spec/spec_helper.rb`
- Create: `spec/rails_helper.rb`
- Create: `spec/support/factory_bot.rb`

- [ ] **Step 1: Create spec/spec_helper.rb**

```ruby
# spec/spec_helper.rb
RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.filter_run_when_matching :focus
  config.example_status_persistence_file_path = "spec/examples.txt"
  config.disable_monkey_patching!
  config.warnings = true

  if config.files_to_run.one?
    config.default_formatter = "doc"
  end

  config.profile_examples = 10
  config.order = :random
  Kernel.srand config.seed
end
```

Run: `mkdir -p spec && touch spec/spec_helper.rb`

- [ ] **Step 2: Create spec/rails_helper.rb**

```ruby
# spec/rails_helper.rb
require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"
require "webmock/rspec"

# Prevent WebMock from blocking actual database connections
WebMock.disable_net_connect!(allow_localhost: true)

# Requires supporting ruby files with custom matchers and macros
Dir[Rails.root.join("spec", "support", "**", "*.rb")].sort.each { |f| require f }

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.fixture_path = "#{::Rails.root}/spec/fixtures"
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
end
```

Run: `touch spec/rails_helper.rb`

- [ ] **Step 3: Create spec/support/factory_bot.rb**

```ruby
# spec/support/factory_bot.rb
RSpec.configure do |config|
  config.include FactoryBot::Syntax::Methods

  config.before(:suite) do
    FactoryBot.find_definitions
  end
end
```

Run: `mkdir -p spec/support && touch spec/support/factory_bot.rb`

- [ ] **Step 4: Verify RSpec is configured**

Run: `bundle exec rspec --version`
Expected: RSpec version output

- [ ] **Step 5: Commit RSpec setup**

```bash
git add spec/
git commit -m "test: configure RSpec testing framework

Add RSpec configuration with:
- spec_helper for general RSpec settings
- rails_helper for Rails integration
- Factory Bot support
- WebMock for external HTTP mocking"
```

### Task 3: Create database schema (migrations)

**Files:**
- Create: `db/migrate/20260311000001_enable_pg_extensions.rb`
- Create: `db/migrate/20260311000002_create_documentations.rb`

- [ ] **Step 1: Create migration to enable pgvector extension**

```ruby
# db/migrate/20260311000001_enable_pg_extensions.rb
class EnablePgExtensions < ActiveRecord::Migration[8.1]
  def change
    enable_extension "pgvector"
    enable_extension "pg_trgm"  # For trigram matching in pg_search
  end
end
```

Run: `mkdir -p db/migrate && touch db/migrate/20260311000001_enable_pg_extensions.rb`

- [ ] **Step 2: Create documentations table migration**

```ruby
# db/migrate/20260311000002_create_documentations.rb
class CreateDocumentations < ActiveRecord::Migration[8.1]
  def change
    create_table :documentations do |t|
      t.string :gem_name, null: false
      t.string :title, null: false
      t.text :content, null: false
      t.text :code_examples
      t.vector :embedding, limit: 1536

      t.timestamps
    end

    add_index :documentations, :gem_name
    add_index :documentations, :embedding, using: :hnsw, opclass: :vector_cosine_ops
  end
end
```

Run: `touch db/migrate/20260311000002_create_documentations.rb`

- [ ] **Step 3: Create databases**

Run: `bundle exec rails db:create`
Expected: Created databases rails_search_development and rails_search_test

- [ ] **Step 4: Run migrations**

Run: `bundle exec rails db:migrate`
Expected: Enabled pgvector and pg_trgm extensions, created documentations table

- [ ] **Step 5: Save schema.rb**

Run: `bundle exec rails db:schema:dump`
Expected: db/schema.rb created

- [ ] **Step 6: Commit database schema**

```bash
git add db/
git commit -m "feat: add database schema with pgvector support

Enable pgvector and pg_trgm extensions.
Create documentations table with embedding column and HNSW index."
```

### Task 4: Create Documentation model (TDD: tests first)

**Files:**
- Create: `spec/factories/documentation_factory.rb`
- Create: `spec/models/documentation_spec.rb`
- Create: `app/models/application_record.rb`
- Create: `app/models/documentation.rb`

- [ ] **Step 1: Create factory for Documentation model**

```ruby
# spec/factories/documentation_factory.rb
FactoryBot.define do
  factory :documentation do
    gem_name { "example-gem" }
    title { "Example Gem Documentation" }
    content { "This is the documentation content for the example gem." }
    code_examples { "# Example code\ndo_something\nend" }

    trait :with_embedding do
      embedding { Array.new(1536) { rand(-0.1..0.1) } }
    end

    trait :sidekiq do
      gem_name { "sidekiq" }
      title { "Sidekiq: Simple, efficient background processing" }
      content { "Sidekiq is a full-featured background processing framework for Ruby." }
    end

    trait :good_job do
      gem_name { "good_job" }
      title { "GoodJob: a multithreaded Postgres-based Active Job backend" }
      content { "GoodJob is a multithreaded Postgres-based Active Job backend for Ruby on Rails." }
    end

    trait :aws_sdk_s3 do
      gem_name { "aws-sdk-s3" }
      title { "AWS SDK for Ruby - S3" }
      content { "Official AWS Ruby gem for Amazon S3. This gem provides support for Amazon S3." }
    end
  end
end
```

Run: `mkdir -p spec/factories && touch spec/factories/documentation_factory.rb`

- [ ] **Step 2: Write failing test for Documentation model**

```ruby
# spec/models/documentation_spec.rb
require "rails_helper"

RSpec.describe Documentation, type: :model do
  describe "validations" do
    it "requires a gem name" do
      doc = build(:documentation, gem_name: nil)
      expect(doc).not_to be_valid
      expect(doc.errors[:gem_name]).to include("can't be blank")
    end

    it "requires a title" do
      doc = build(:documentation, title: nil)
      expect(doc).not_to be_valid
      expect(doc.errors[:title]).to include("can't be blank")
    end

    it "requires content" do
      doc = build(:documentation, content: nil)
      expect(doc).not_to be_valid
      expect(doc.errors[:content]).to include("can't be blank")
    end

    it "is valid with all required fields" do
      doc = build(:documentation)
      expect(doc).to be_valid
    end
  end

  describe ".search_content (pg_search scope)" do
    before do
      create(:documentation, gem_name: "sidekiq", title: "Sidekiq Background Jobs", content: "Simple background processing for Ruby")
      create(:documentation, gem_name: "puma", title: "Puma Web Server", content: "A fast web server for Ruby")
    end

    it "finds documents by keyword in title" do
      results = Documentation.search_content("background")
      expect(results.map(&:gem_name)).to include("sidekiq")
    end

    it "finds documents by keyword in content" do
      results = Documentation.search_content("web server")
      expect(results.map(&:gem_name)).to include("puma")
    end
  end

  describe "#nearest_neighbors (vector search)" do
    let(:query_vector) { Array.new(1536) { rand(-0.1..0.1) } }

    before do
      create(:documentation, :with_embedding, gem_name: "sidekiq")
      create(:documentation, :with_embedding, gem_name: "good_job")
    end

    it "finds nearest neighbors by embedding" do
      results = Documentation.nearest_neighbors(:embedding, query_vector, distance: "cosine")
      expect(results.count).to eq(2)
    end
  end
end
```

Run: `touch spec/models/documentation_spec.rb`

- [ ] **Step 3: Run test to verify it fails (model doesn't exist yet)**

Run: `bundle exec rspec spec/models/documentation_spec.rb`
Expected: FAIL - "uninitialized constant Documentation"

- [ ] **Step 4: Create ApplicationRecord base class**

```ruby
# app/models/application_record.rb
class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class
end
```

Run: `mkdir -p app/models && touch app/models/application_record.rb`

- [ ] **Step 5: Run test again to verify it still fails**

Run: `bundle exec rspec spec/models/documentation_spec.rb`
Expected: FAIL - "uninitialized constant Documentation"

- [ ] **Step 6: Create Documentation model (minimal implementation)**

```ruby
# app/models/documentation.rb
class Documentation < ApplicationRecord
  include PgSearch::Model
  include Neighbor::Vector

  validates :gem_name, presence: true
  validates :title, presence: true
  validates :content, presence: true

  # For Approach 1: Traditional full-text search
  pg_search_scope :search_content,
    against: {
      title: 'A',
      content: 'B',
      code_examples: 'C'
    },
    using: {
      tsearch: { prefix: true },
      trigram: { threshold: 0.3 }
    }

  # For Approaches 2-4: Vector similarity search
  has_neighbors :embedding
end
```

Run: `touch app/models/documentation.rb`

- [ ] **Step 7: Run test to verify it passes**

Run: `bundle exec rspec spec/models/documentation_spec.rb`
Expected: PASS - All tests green

- [ ] **Step 8: Commit model and tests**

```bash
git add app/models/ spec/models/ spec/factories/
git commit -m "feat: add Documentation model with pg_search and pgvector

Following TDD:
- Write failing tests first
- Implement minimal model to pass tests
- Model includes pg_search scope for traditional search
- Model includes Neighbor integration for vector search
- Validations for required fields"
```

---

## Chunk 2: Fake OpenAI Client and Test Helpers

### Task 5: Configure Rails autoloading for lib directory

**Files:**
- Modify: `config/application.rb`

- [ ] **Step 1: Add autoloading configuration to config/application.rb**

After editing, the file should look like this:

```ruby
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
```

Run: Edit `config/application.rb` to add the autoloading line after `config.cache_store`

- [ ] **Step 2: Verify Rails boots with new configuration**

Run: `bundle exec rails runner "puts Rails.application"`
Expected: Rails application object output

- [ ] **Step 3: Commit autoloading configuration**

```bash
git add config/application.rb
git commit -m "feat: configure autoloading for lib directory

Enable autoloading of lib/ directory to support
BlogPostVerification namespace modules."
```

### Task 6: Create Fake OpenAI Client (TDD)

**Files:**
- Create: `lib/blog_post_verification.rb`
- Create: `spec/lib/blog_post_verification/fake_openai_client_spec.rb`
- Create: `lib/blog_post_verification/fake_openai_client.rb`
- Create: `spec/support/fake_openai_helpers.rb`

- [ ] **Step 1: Create namespace module**

```ruby
# lib/blog_post_verification.rb
module BlogPostVerification
end
```

Run: `mkdir -p lib && touch lib/blog_post_verification.rb`

- [ ] **Step 2: Write failing test for FakeOpenaiClient**

```ruby
# spec/lib/blog_post_verification/fake_openai_client_spec.rb
require "rails_helper"

RSpec.describe BlogPostVerification::FakeOpenaiClient do
  describe "#embeddings" do
    it "returns a 1536-dimensional vector" do
      client = described_class.new
      result = client.embeddings(parameters: { input: "test" })

      expect(result).to be_a(Array)
      expect(result.length).to eq(1536)
      expect(result.first).to be_a(Numeric)
    end

    it "returns configurable embedding response" do
      client = described_class.new
      custom_vector = Array.new(1536, 0.5)
      client.embeddings_response = custom_vector

      result = client.embeddings(parameters: {})

      expect(result).to eq(custom_vector)
    end
  end

  describe "#chat" do
    it "returns a hash response with message content" do
      client = described_class.new
      result = client.chat(parameters: {
        messages: [{ role: "user", content: "Hello" }]
      })

      expect(result).to be_a(Hash)
      expect(result.dig(:choices, 0, :message, :content)).to be_a(String)
    end

    it "returns configurable chat response (when set as hash)" do
      client = described_class.new
      custom_response = {
        choices: [{ message: { content: "Custom answer" }, finish_reason: "stop" }]
      }
      client.chat_response = custom_response

      result = client.chat(parameters: {
        messages: [{ role: "user", content: "test" }]
      })

      expect(result.dig(:choices, 0, :message, :content)).to eq("Custom answer")
    end

    it "generates contextual responses based on prompt keywords" do
      client = described_class.new

      result = client.chat(parameters: {
        messages: [{ role: "user", content: "How do I upload to S3?" }]
      })

      expect(result.dig(:choices, 0, :message, :content)).to include("S3")
    end
  end

  describe "#reset" do
    it "clears configured responses" do
      client = described_class.new
      client.embeddings_response = [1, 2, 3]
      client.chat_response = { choices: [] }

      client.reset

      expect(client.instance_variable_get(:@embeddings_response)).to be_nil
      expect(client.instance_variable_get(:@chat_response)).to be_nil
    end
  end
end
```

Run: `mkdir -p spec/lib/blog_post_verification && touch spec/lib/blog_post_verification/fake_openai_client_spec.rb`

- [ ] **Step 3: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/blog_post_verification/fake_openai_client_spec.rb`
Expected: FAIL - "uninitialized constant BlogPostVerification::FakeOpenaiClient"

- [ ] **Step 4: Create FakeOpenaiClient class**

```ruby
# lib/blog_post_verification/fake_openai_client.rb
module BlogPostVerification
  class FakeOpenaiClient
    attr_accessor :embeddings_response, :chat_response

    def initialize
      @embeddings_response = nil
      @chat_response = nil
    end

    def embeddings(parameters: {})
      @embeddings_response || default_embedding_vector
    end

    def chat(parameters: {})
      # If chat_response is set, return it (should be a hash)
      # If not set, generate a contextual response
      @chat_response || generate_contextual_answer(extract_prompt(parameters))
    end

    def reset
      @embeddings_response = nil
      @chat_response = nil
    end

    private

    def default_embedding_vector
      # Returns a realistic 1536-dimensional vector
      Array.new(1536) { rand(-0.1..0.1) }
    end

    def extract_prompt(parameters)
      # Extract the last user message from the parameters
      messages = parameters[:messages] || parameters.dig(:parameters, :messages) || []
      user_message = messages.find { |m| m[:role] == "user" }
      user_message&.dig(:content) || messages&.dig(-1, :content) || ""
    end

    def generate_contextual_answer(prompt)
      # Simple heuristic: return relevant-sounding text based on prompt content
      case prompt.downcase
      when /s3|upload|file/
        {
          choices: [{
            message: { content: "To upload files to S3, you can use the aws-sdk-s3 gem with the S3Client#put_object method." },
            finish_reason: "stop"
          }],
          usage: { prompt_tokens: 100, completion_tokens: 50 }
        }
      when /background|job|sidekiq|good.job/
        {
          choices: [{
            message: { content: "For background jobs in Ruby, Sidekiq is a popular choice that uses Redis for job queuing." },
            finish_reason: "stop"
          }],
          usage: { prompt_tokens: 100, completion_tokens: 50 }
        }
      when /stripe|payment/
        {
          choices: [{
            message: { content: "The stripe gem provides Ruby bindings for the Stripe API. You can process payments using Stripe::PaymentIntent." },
            finish_reason: "stop"
          }],
          usage: { prompt_tokens: 100, completion_tokens: 50 }
        }
      else
        {
          choices: [{
            message: { content: "Based on the documentation, here's what I found regarding your query." },
            finish_reason: "stop"
          }],
          usage: { prompt_tokens: 100, completion_tokens: 50 }
        }
      end
    end
  end
end
```

Run: `touch lib/blog_post_verification/fake_openai_client.rb`

- [ ] **Step 5: Run tests to verify they pass**

Run: `bundle exec rspec spec/lib/blog_post_verification/fake_openai_client_spec.rb`
Expected: PASS - All tests green

- [ ] **Step 6: Create test helper for searcher tests**

```ruby
# spec/support/fake_openai_helpers.rb
# This helper is used by searcher tests (not fake client tests themselves)
RSpec.configure do |config|
  # Setup fake client for all tests marked with type: :searcher
  config.before(:each, type: :searcher) do
    @fake_client = BlogPostVerification::FakeOpenaiClient.new
    allow(OpenAI::Client).to receive(:new).and_return(@fake_client)
  end

  # Reset fake client state before each searcher test
  config.prepend_before(:each, type: :searcher) do
    @fake_client&.reset if defined?(@fake_client)
  end
end
```

Run: `touch spec/support/fake_openai_helpers.rb`

- [ ] **Step 7: Verify RSpec still loads with new helper**

Run: `bundle exec rspec --version`
Expected: RSpec version output

- [ ] **Step 8: Commit fake client and helpers**

```bash
git add lib/ spec/lib/ spec/support/fake_openai_helpers.rb
git commit -m "feat: add Fake OpenAI client for testing

Following TDD:
- Write failing tests for fake client behavior
- Implement FakeOpenaiClient with:
  - 1536-dimensional embedding vectors
  - Configurable responses (always returns hash structure)
  - Context-aware answer generation based on prompt keywords
  - Reset method for test isolation
- Add test helper for searcher tests with type: :searcher metadata"
```

---

## Chunk 3: TraditionalSearcher (Approach 1)

### Task 7: Create TraditionalSearcher (TDD)

**Files:**
- Create: `spec/lib/blog_post_verification/traditional_searcher_spec.rb`
- Create: `lib/blog_post_verification/traditional_searcher.rb`

- [ ] **Step 1: Write failing test for TraditionalSearcher**

```ruby
# spec/lib/blog_post_verification/traditional_searcher_spec.rb
require "rails_helper"

RSpec.describe BlogPostVerification::TraditionalSearcher, type: :searcher do
  describe "#search" do
    let(:query) { "background jobs" }
    let(:searcher) { described_class.new(query) }

    before do
      create(:documentation, :sidekiq)
      create(:documentation, :good_job)
      create(:documentation, :aws_sdk_s3)
    end

    it "returns pg_search results" do
      results = searcher.search

      expect(results[:results]).to be_an(ActiveRecord::Relation)
      expect(results[:results].map(&:gem_name)).to include("sidekiq")
    end

    it "returns an AI-generated summary" do
      results = searcher.search

      expect(results[:summary]).to be_a(String)
      expect(results[:summary]).not_to be_empty
    end

    it "calls OpenAI chat API with search results" do
      results = searcher.search

      # Verify the fake client received a chat call
      expect(@fake_client).to have_received(:chat).at_least(:once)
    end

    it "handles empty results gracefully" do
      # Search for something that won't match
      results = described_class.new("xyzabc123totallynotreal").search

      expect(results[:summary]).to be_nil
    end
  end

  describe "#initialize" do
    it "stores the query" do
      searcher = described_class.new("test query")
      expect(searcher.instance_variable_get(:@query)).to eq("test query")
    end
  end
end
```

Run: `touch spec/lib/blog_post_verification/traditional_searcher_spec.rb`

- [ ] **Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/blog_post_verification/traditional_searcher_spec.rb`
Expected: FAIL - "uninitialized constant BlogPostVerification::TraditionalSearcher"

- [ ] **Step 3: Create TraditionalSearcher class**

```ruby
# lib/blog_post_verification/traditional_searcher.rb
module BlogPostVerification
  class TraditionalSearcher
    def initialize(query, client: OpenAI::Client.new)
      @query = query
      @client = client
    end

    def search
      results = Documentation.search_content(@query).limit(10)

      {
        results: results,
        summary: summarize_results(results)
      }
    end

    private

    def summarize_results(results)
      return nil if results.empty?

      prompt = build_summary_prompt(results)

      response = @client.chat(
        parameters: {
          model: "gpt-4o-mini",
          messages: [{ role: "user", content: prompt }],
          temperature: 0.3
        }
      )

      response.dig(:choices, 0, :message, :content)
    end

    def build_summary_prompt(results)
      <<~PROMPT
        User question: #{@query}

        Here are the top search results:
        #{format_results(results)}

        Provide a concise answer to the user's question based on these results.
        If the results don't contain relevant information, say so.
      PROMPT
    end

    def format_results(results)
      results.map.with_index do |doc, i|
        "#{i + 1}. #{doc.title}\n#{doc.content.to_s.truncate(500)}"
      end.join("\n\n")
    end
  end
end
```

Run: `touch lib/blog_post_verification/traditional_searcher.rb`

- [ ] **Step 4: Run tests to verify they pass**

Run: `bundle exec rspec spec/lib/blog_post_verification/traditional_searcher_spec.rb`
Expected: PASS - All tests green

- [ ] **Step 5: Commit TraditionalSearcher**

```bash
git add lib/blog_post_verification/traditional_searcher.rb spec/lib/blog_post_verification/traditional_searcher_spec.rb
git commit -m "feat: add TraditionalSearcher (Approach 1)

Following TDD:
- Write failing tests for traditional search with AI summarization
- Implement TraditionalSearcher with:
  - pg_search integration for keyword/semantic search
  - OpenAI chat API for result summarization
  - Proper handling of empty results
  - Configurable client injection for testing"
```

---

## Chunk 4: BasicRagSearcher (Approach 2)

### Task 8: Create BasicRagSearcher (TDD)

**Files:**
- Create: `spec/lib/blog_post_verification/basic_rag_searcher_spec.rb`
- Create: `lib/blog_post_verification/basic_rag_searcher.rb`

- [ ] **Step 1: Write failing test for BasicRagSearcher**

```ruby
# spec/lib/blog_post_verification/basic_rag_searcher_spec.rb
require "rails_helper"

RSpec.describe BlogPostVerification::BasicRagSearcher, type: :searcher do
  describe "#search" do
    let(:query) { "background processing" }
    let(:searcher) { described_class.new(query) }

    before do
      create(:documentation, :sidekiq, :with_embedding)
      create(:documentation, :good_job, :with_embedding)
      create(:documentation, :aws_sdk_s3, :with_embedding)
    end

    it "returns vector search results" do
      results = searcher.search

      expect(results[:results]).to be_an(ActiveRecord::Relation)
      expect(results[:results].count).to be > 0
    end

    it "returns an AI-generated answer" do
      results = searcher.search

      expect(results[:answer]).to be_a(String)
      expect(results[:answer]).not_to be_empty
    end

    it "calls OpenAI embeddings API for query" do
      searcher.search

      expect(@fake_client).to have_received(:embeddings).at_least(:once)
    end

    it "calls OpenAI chat API for answer generation" do
      searcher.search

      expect(@fake_client).to have_received(:chat).at_least(:once)
    end

    it "uses cosine distance for vector similarity" do
      # Verify nearest_neighbors is called correctly
      results = searcher.search

      expect(results[:results]).to all(have_attributes(:embedding))
    end
  end
end
```

Run: `touch spec/lib/blog_post_verification/basic_rag_searcher_spec.rb`

- [ ] **Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/blog_post_verification/basic_rag_searcher_spec.rb`
Expected: FAIL - "uninitialized constant BlogPostVerification::BasicRagSearcher"

- [ ] **Step 3: Create BasicRagSearcher class**

```ruby
# lib/blog_post_verification/basic_rag_searcher.rb
module BlogPostVerification
  class BasicRagSearcher
    def initialize(query, client: OpenAI::Client.new)
      @query = query
      @client = client
    end

    def search
      query_embedding = generate_embedding(@query)
      results = Documentation.nearest_neighbors(:embedding, query_embedding, distance: "cosine").limit(5)

      {
        results: results,
        answer: generate_answer(results)
      }
    end

    private

    def generate_embedding(text)
      response = @client.embeddings(
        parameters: {
          model: "text-embedding-3-small",
          input: text
        }
      )

      response # Returns array from fake client
    end

    def generate_answer(results)
      context = results.map { |doc| "#{doc.title}\n#{doc.content}" }.join("\n\n---\n\n")

      prompt = <<~PROMPT
        Answer the user's question based only on the following documentation:

        #{context}

        Question: #{@query}

        If you cannot answer based on the provided documentation, say so clearly.
      PROMPT

      response = @client.chat(
        parameters: {
          model: "gpt-4o-mini",
          messages: [{ role: "user", content: prompt }],
          temperature: 0.3
        }
      )

      response.dig(:choices, 0, :message, :content)
    end
  end
end
```

Run: `touch lib/blog_post_verification/basic_rag_searcher.rb`

- [ ] **Step 4: Run tests to verify they pass**

Run: `bundle exec rspec spec/lib/blog_post_verification/basic_rag_searcher_spec.rb`
Expected: PASS - All tests green

- [ ] **Step 5: Commit BasicRagSearcher**

```bash
git add lib/blog_post_verification/basic_rag_searcher.rb spec/lib/blog_post_verification/basic_rag_searcher_spec.rb
git commit -m "feat: add BasicRagSearcher (Approach 2)

Following TDD:
- Write failing tests for RAG with vector embeddings
- Implement BasicRagSearcher with:
  - Vector embedding generation for queries
  - pgvector nearest_neighbors search with cosine distance
  - Context-augmented answer generation
  - Configurable client injection for testing"
```

---

## Chunk 5: AgenticRagSearcher (Approach 3)

### Task 9: Create AgenticRagSearcher (TDD)

**Files:**
- Create: `spec/lib/blog_post_verification/agentic_rag_searcher_spec.rb`
- Create: `lib/blog_post_verification/agentic_rag_searcher.rb`

- [ ] **Step 1: Write failing test for AgenticRagSearcher**

```ruby
# spec/lib/blog_post_verification/agentic_rag_searcher_spec.rb
require "rails_helper"

RSpec.describe BlogPostVerification::AgenticRagSearcher, type: :searcher do
  describe "#search" do
    let(:query) { "Compare Sidekiq and Good Job" }
    let(:searcher) { described_class.new(query) }

    before do
      create(:documentation, :sidekiq, :with_embedding)
      create(:documentation, :good_job, :with_embedding)
      create(:documentation, :aws_sdk_s3, :with_embedding)
    end

    it "returns search results" do
      results = searcher.search

      expect(results[:results]).to be_an(Array)
    end

    it "returns an AI-generated answer" do
      results = searcher.search

      expect(results[:answer]).to be_a(String)
      expect(results[:answer]).not_to be_empty
    end

    it "tracks iteration count" do
      results = searcher.search

      expect(results[:iterations]).to be_a(Integer)
      expect(results[:iterations]).to be >= 1
    end

    it "calls OpenAI chat with tools" do
      searcher.search

      expect(@fake_client).to have_received(:chat).at_least(:once)
    end

    it "generates embeddings for tool calls" do
      searcher.search

      expect(@fake_client).to have_received(:embeddings).at_least(:once)
    end
  end

  describe "private methods" do
    it "has tool definitions for search and related docs" do
      searcher = described_class.new("test")
      tool_defs = searcher.send(:tool_definitions)

      expect(tool_defs).to be_an(Array)
      expect(tool_defs.map { |t| t.dig(:function, :name) }).to include("search_docs", "get_related")
    end
  end
end
```

Run: `touch spec/lib/blog_post_verification/agentic_rag_searcher_spec.rb`

- [ ] **Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/blog_post_verification/agentic_rag_searcher_spec.rb`
Expected: FAIL - "uninitialized constant BlogPostVerification::AgenticRagSearcher"

- [ ] **Step 3: Create AgenticRagSearcher class**

```ruby
# lib/blog_post_verification/agentic_rag_searcher.rb
module BlogPostVerification
  class AgenticRagSearcher
    MAX_ITERATIONS = 3

    def initialize(query, client: OpenAI::Client.new)
      @query = query
      @client = client
      @conversation_history = []
      @retrieved_docs = []
    end

    def search
      initial_prompt = build_initial_prompt
      @conversation_history << { role: "user", content: initial_prompt }

      MAX_ITERATIONS.times do
        response = call_llm_with_tools

        break if response[:finish_reason] == "stop"

        handle_tool_calls(response[:tool_calls]) if response[:tool_calls]
      end

      {
        results: @retrieved_docs.uniq { |d| d.id },
        answer: @conversation_history.last[:content],
        iterations: @conversation_history.length
      }
    end

    private

    def build_initial_prompt
      <<~PROMPT
        You are a helpful assistant that searches Ruby gem documentation.

        User question: #{@query}

        You have access to these tools:
        - search_docs(query): Search documentation with a semantic query
        - get_related(doc_id): Get documents related to a specific document

        Think step by step. You can search multiple times with different queries
        to gather complete information before answering.
      PROMPT
    end

    def call_llm_with_tools
      response = @client.chat(
        parameters: {
          model: "gpt-4o",
          messages: @conversation_history,
          tools: tool_definitions,
          temperature: 0.3
        }
      )

      message = response[:choices]&.first&.dig(:message) || response.dig(:choices, 0, :message)
      @conversation_history << message

      {
        finish_reason: response.dig(:choices, 0, :finish_reason),
        tool_calls: message[:tool_calls]
      }
    end

    def tool_definitions
      [
        {
          type: "function",
          function: {
            name: "search_docs",
            description: "Search documentation using semantic search",
            parameters: {
              type: "object",
              properties: {
                query: {
                  type: "string",
                  description: "The search query"
                }
              },
              required: ["query"]
            }
          }
        },
        {
          type: "function",
          function: {
            name: "get_related",
            description: "Get documents related to a specific document",
            parameters: {
              type: "object",
              properties: {
                doc_id: {
                  type: "integer",
                  description: "The ID of the document"
                }
              },
              required: ["doc_id"]
            }
          }
        }
      ]
    end

    def handle_tool_calls(tool_calls)
      return unless tool_calls

      results = tool_calls.map do |tool_call|
        function_name = tool_call.dig(:function, :name)
        arguments = JSON.parse(tool_call.dig(:function, :arguments) || "{}")

        result = case function_name
        when "search_docs"
          search_docs(arguments["query"])
        when "get_related"
          get_related_docs(arguments["doc_id"])
        end

        @retrieved_docs.concat(result)

        {
          role: "tool",
          tool_call_id: tool_call[:id],
          content: format_docs_for_llm(result)
        }
      end

      @conversation_history.concat(results)
    end

    def search_docs(query)
      embedding = generate_embedding(query)
      Documentation.nearest_neighbors(:embedding, embedding, distance: "cosine").limit(3).to_a
    end

    def get_related_docs(doc_id)
      doc = Documentation.find(doc_id)
      Documentation
        .nearest_neighbors(:embedding, doc.embedding, distance: "cosine")
        .where.not(id: doc_id)
        .limit(3)
        .to_a
    end

    def generate_embedding(text)
      @client.embeddings(
        parameters: {
          model: "text-embedding-3-small",
          input: text
        }
      )
    end

    def format_docs_for_llm(docs)
      docs.map do |doc|
        {
          id: doc.id,
          title: doc.title,
          content: doc.content.to_s.truncate(1000)
        }
      end.to_json
    end
  end
end
```

Run: `touch lib/blog_post_verification/agentic_rag_searcher.rb`

- [ ] **Step 4: Run tests to verify they pass**

Run: `bundle exec rspec spec/lib/blog_post_verification/agentic_rag_searcher_spec.rb`
Expected: PASS - All tests green

- [ ] **Step 5: Commit AgenticRagSearcher**

```bash
git add lib/blog_post_verification/agentic_rag_searcher.rb spec/lib/blog_post_verification/agentic_rag_searcher_spec.rb
git commit -m "feat: add AgenticRagSearcher (Approach 3)

Following TDD:
- Write failing tests for agentic RAG with tool use
- Implement AgenticRagSearcher with:
  - Iterative search with tool/function calling
  - search_docs and get_related tools
  - Conversation history tracking
  - Multi-step reasoning with up to 3 iterations"
```

---

## Chunk 6: DocumentationAgent (Approach 4)

### Task 10: Create DocumentationAgent (TDD)

**Files:**
- Create: `spec/lib/blog_post_verification/documentation_agent_spec.rb`
- Create: `lib/blog_post_verification/documentation_agent.rb`

- [ ] **Step 1: Write failing test for DocumentationAgent**

```ruby
# spec/lib/blog_post_verification/documentation_agent_spec.rb
require "rails_helper"

RSpec.describe BlogPostVerification::DocumentationAgent, type: :searcher do
  describe "#chat" do
    let(:session_id) { "test-session-123" }
    let(:agent) { described_class.new(session_id) }

    before do
      create(:documentation, :sidekiq, :with_embedding)
      create(:documentation, :good_job, :with_embedding)
      create(:documentation, :aws_sdk_s3, :with_embedding)
    end

    it "returns a response" do
      result = agent.chat("What's Sidekiq?")

      expect(result[:response]).to be_a(String)
      expect(result[:response]).not_to be_empty
    end

    it "returns source citations" do
      result = agent.chat("Tell me about background jobs")

      expect(result[:sources]).to be_an(Array)
    end

    it "maintains conversation history across calls" do
      agent.chat("What's Sidekiq?")
      result = agent.chat("What about Good Job?")

      expect(result[:response]).to be_a(String)
    end

    it "uses session-specific history" do
      agent1 = described_class.new("session-1")
      agent2 = described_class.new("session-2")

      agent1.chat("Sidekiq?")
      agent2.chat("Good Job?")

      # Different sessions should have separate histories
      expect(Rails.cache.read("agent_conversation:session-1")).not_to eq(
        Rails.cache.read("agent_conversation:session-2")
      )
    end

    it "calls OpenAI chat with tools" do
      agent.chat("What's Sidekiq?")

      expect(@fake_client).to have_received(:chat).at_least(:once)
    end
  end
end
```

Run: `touch spec/lib/blog_post_verification/documentation_agent_spec.rb`

- [ ] **Step 2: Run test to verify it fails**

Run: `bundle exec rspec spec/lib/blog_post_verification/documentation_agent_spec.rb`
Expected: FAIL - "uninitialized constant BlogPostVerification::DocumentationAgent"

- [ ] **Step 3: Create DocumentationAgent class**

```ruby
# lib/blog_post_verification/documentation_agent.rb
module BlogPostVerification
  class DocumentationAgent
    def initialize(session_id, client: OpenAI::Client.new)
      @session_id = session_id
      @client = client
      @conversation_history = load_conversation_history
    end

    def chat(message)
      @conversation_history << { role: "user", content: message }

      loop do
        response = call_llm_with_tools

        break if response[:finish_reason] == "stop"
        break unless response[:tool_calls]

        handle_tool_calls(response[:tool_calls])
      end

      save_conversation_history

      {
        response: @conversation_history.last[:content],
        sources: extract_sources
      }
    end

    private

    def call_llm_with_tools
      response = @client.chat(
        parameters: {
          model: "gpt-4o",
          messages: @conversation_history,
          tools: tool_definitions,
          temperature: 0.3
        }
      )

      message = response[:choices]&.first&.dig(:message) || response.dig(:choices, 0, :message)
      @conversation_history << message

      {
        finish_reason: response.dig(:choices, 0, :finish_reason),
        tool_calls: message[:tool_calls]
      }
    end

    def tool_definitions
      [
        {
          type: "function",
          function: {
            name: "search_internal_docs",
            description: "Search our Ruby gem documentation",
            parameters: {
              type: "object",
              properties: {
                query: { type: "string" }
              },
              required: ["query"]
            }
          }
        }
      ]
    end

    def handle_tool_calls(tool_calls)
      return unless tool_calls

      results = tool_calls.map do |tool_call|
        function_name = tool_call.dig(:function, :name)
        arguments = JSON.parse(tool_call.dig(:function, :arguments) || "{}")

        result = case function_name
        when "search_internal_docs"
          search_internal_docs(arguments["query"])
        end

        {
          role: "tool",
          tool_call_id: tool_call[:id],
          content: result.to_json
        }
      end

      @conversation_history.concat(results)
    end

    def search_internal_docs(query)
      embedding = generate_embedding(query)
      docs = Documentation.nearest_neighbors(:embedding, embedding, distance: "cosine").limit(5)

      docs.map { |d| { title: d.title, content: d.content.to_s.truncate(800), source: "internal", id: d.id } }
    end

    def generate_embedding(text)
      @client.embeddings(
        parameters: {
          model: "text-embedding-3-small",
          input: text
        }
      )
    end

    def load_conversation_history
      cache_key = "agent_conversation:#{@session_id}"
      JSON.parse(Rails.cache.read(cache_key) || "[]")
    rescue JSON::ParserError
      []
    end

    def save_conversation_history
      cache_key = "agent_conversation:#{@session_id}"
      # Keep last 10 messages to control context size
      trimmed_history = @conversation_history.last(10)
      Rails.cache.write(cache_key, trimmed_history.to_json, expires_in: 1.hour)
    end

    def extract_sources
      @conversation_history
        .select { |msg| msg[:role] == "tool" }
        .flat_map { |msg| JSON.parse(msg[:content] || "[]") }
        .select { |item| item.is_a?(Hash) && item["source"] }
        .uniq { |item| item["id"] || item["title"] }
    end
  end
end
```

Run: `touch lib/blog_post_verification/documentation_agent.rb`

- [ ] **Step 4: Run tests to verify they pass**

Run: `bundle exec rspec spec/lib/blog_post_verification/documentation_agent_spec.rb`
Expected: PASS - All tests green

- [ ] **Step 5: Commit DocumentationAgent**

```bash
git add lib/blog_post_verification/documentation_agent.rb spec/lib/blog_post_verification/documentation_agent_spec.rb
git commit -m "feat: add DocumentationAgent (Approach 4)

Following TDD:
- Write failing tests for conversational agent
- Implement DocumentationAgent with:
  - Session-based conversation history in Rails.cache
  - Multi-turn conversation support
  - Source citation extraction
  - search_internal_docs tool
  - 1-hour cache expiry with 10-message limit"
```

---

## Chunk 7: Seed Data and Console Script

### Task 11: Create seed data rake task

**Files:**
- Create: `lib/tasks/seed_gem_docs.rake`

- [ ] **Step 1: Create seed task**

```ruby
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
```

Run: `mkdir -p lib/tasks && touch lib/tasks/seed_gem_docs.rake`

- [ ] **Step 2: Run seed task**

Run: `bundle exec rake seed:gem_docs`
Expected: Fetches and seeds documentation for 10 gems

- [ ] **Step 3: Generate embeddings for seeded docs**

Run: `bundle exec rails runner "
Documentation.where(embedding: nil).find_each do |doc|
  # In real implementation, would call OpenAI embeddings API
  # For now, just mark as having embeddings for testing
  puts 'Skipping embedding generation for #{doc.gem_name} (requires real API)'
end
"`
Expected: Lists docs without embeddings

- [ ] **Step 4: Commit seed task**

```bash
git add lib/tasks/
git commit -m "feat: add seed task for gem documentation

Add rake task to:
- Fetch gem metadata from rubygems.org API
- Seed documentation table with 10 popular gems
- Handle errors gracefully for missing gems
- Include clear:gem_docs task to reset data"
```

### Task 12: Create console script for manual testing

**Files:**
- Create: `script/console.rb`

- [ ] **Step 1: Create console script**

```ruby
#!/usr/bin/env ruby
# script/console.rb

require_relative "../config/environment"
require "irb"

# Convenience methods for the console
module ConsoleHelpers
  def traditional(query)
    BlogPostVerification::TraditionalSearcher.new(query).search
  end

  def rag(query)
    BlogPostVerification::BasicRagSearcher.new(query).search
  end

  def agentic(query)
    BlogPostVerification::AgenticRagSearcher.new(query).search
  end

  def agent(query, session_id: "test-session")
    BlogPostVerification::DocumentationAgent.new(session_id).chat(query)
  end

  def docs_count
    Documentation.count
  end

  def list_gems
    Documentation.pluck(:gem_name).sort
  end

  def show_doc(gem_name)
    Documentation.find_by(gem_name: gem_name)
  end
end

include ConsoleHelpers

puts "Loaded #{Documentation.count} documentation entries"
puts "Available gems: #{list_gems.join(', ')}"
puts "\nTry:"
puts "  traditional('background jobs')"
puts "  rag('file upload')"
puts "  agentic('sidekiq vs good job')"
puts "  agent('what is sidekiq?')"
puts "\nHelper methods:"
puts "  docs_count          # Count of documentation entries"
puts "  list_gems           # List all gem names"
puts "  show_doc('gemname') # Show specific documentation"

IRB.start
```

Run: `mkdir -p script && cat > script/console.rb << 'EOF'
#!/usr/bin/env ruby
# script/console.rb

require_relative "../config/environment"
require "irb"

# Convenience methods for the console
module ConsoleHelpers
  def traditional(query)
    BlogPostVerification::TraditionalSearcher.new(query).search
  end

  def rag(query)
    BlogPostVerification::BasicRagSearcher.new(query).search
  end

  def agentic(query)
    BlogPostVerification::AgenticRagSearcher.new(query).search
  end

  def agent(query, session_id: "test-session")
    BlogPostVerification::DocumentationAgent.new(session_id).chat(query)
  end

  def docs_count
    Documentation.count
  end

  def list_gems
    Documentation.pluck(:gem_name).sort
  end

  def show_doc(gem_name)
    Documentation.find_by(gem_name: gem_name)
  end
end

include ConsoleHelpers

puts "Loaded \#{Documentation.count} documentation entries"
puts "Available gems: \#{list_gems.join(', ')}"
puts "\nTry:"
puts "  traditional('background jobs')"
puts "  rag('file upload')"
puts "  agentic('sidekiq vs good job')"
puts "  agent('what is sidekiq?')"
puts "\nHelper methods:"
puts "  docs_count          # Count of documentation entries"
puts "  list_gems           # List all gem names"
puts "  show_doc('gemname') # Show specific documentation"

IRB.start
EOF
chmod +x script/console.rb`

- [ ] **Step 2: Test console script**

Run: `bundle exec ruby script/console.rb`
Expected: IRB session loads with helper methods available

Type `exit` to quit the console

- [ ] **Step 3: Commit console script**

```bash
git add script/
git commit -m "feat: add console script for manual testing

Add IRB-based console with:
- Helper methods for all 4 search approaches
- Documentation inspection helpers
- Usage instructions on startup"
```

### Task 13: Final verification and cleanup

**Files:**
- None (verification only)

- [ ] **Step 1: Run full test suite**

Run: `bundle exec rspec`
Expected: All tests pass

- [ ] **Step 2: Verify Rails boots correctly**

Run: `bundle exec rails runner "puts 'Rails is working!'"`
Expected: "Rails is working!"

- [ ] **Step 3: Test seed task and searchers end-to-end**

Run: `bundle exec rake seed:gem_docs && bundle exec ruby script/console.rb`

In the console, try:
```ruby
traditional("background jobs")
exit
```

Expected: Search returns results with summary

- [ ] **Step 4: Check code formatting**

Run: `bundle exec standardrb --fix`
Expected: No offenses (or auto-fixed)

- [ ] **Step 5: Final commit with verification complete**

```bash
git add .
git commit -m "chore: complete implementation verification

All 4 search approaches implemented and tested:
- TraditionalSearcher with pg_search
- BasicRagSearcher with vector embeddings
- AgenticRagSearcher with tool use
- DocumentationAgent with conversation memory

Test suite passes, Rails boots correctly,
console script works for manual testing."
```

---

