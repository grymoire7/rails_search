# Blog Post Code Verification Design

**Date:** 2026-03-11
**Status:** Approved

## Overview

Create a minimal Rails API application to verify the code examples from the "Search with AI four ways" blog post. The verification will use a real Postgres database with mocked OpenAI API calls.

## Goals

1. Verify all 4 search approaches from the blog post work correctly
2. Use real database interactions (pg_search, pgvector)
3. Mock OpenAI API calls to avoid costs and flakiness
4. Keep each approach independently testable and maintainable
5. Provide console scripts for manual verification

## Non-Goals

- Building a production-ready search application
- Creating a full web UI
- Making real OpenAI API calls
- Implementing all blog post content (e.g., hybrid search, chunking examples live in tests/console, not as separate code)

## Project Structure

```
rails_search/
├── app/
│   └── models/
│       ├── application_record.rb
│       ├── documentation.rb                 # Main model with pg_search and pgvector
│       └── documentation_chunk.rb           # For chunking strategy demo
├── lib/
│   ├── blog_post_verification/
│   │   ├── fake_openai_client.rb            # Mock OpenAI API
│   │   ├── traditional_searcher.rb          # Approach 1
│   │   ├── basic_rag_searcher.rb            # Approach 2
│   │   ├── agentic_rag_searcher.rb          # Approach 3
│   │   └── documentation_agent.rb           # Approach 4
│   └── tasks/
│       └── seed_gem_docs.rake               # Fetch and seed real gem READMEs
├── spec/
│   ├── factories/
│   │   └── documentation_factory.rb
│   ├── support/
│   │   └── fake_openai_helpers.rb           # Test helpers for configuring fake client
│   ├── traditional_searcher_spec.rb
│   ├── basic_rag_searcher_spec.rb
│   ├── agentic_rag_searcher_spec.rb
│   └── documentation_agent_spec.rb
├── script/
│   └── console.rb                           # REPL for manual testing
├── Gemfile
├── Rakefile
└── config/database.yml                       # Postgres connection
```

## Database Schema

Single `documentations` table with columns supporting all 4 approaches:

```ruby
ActiveRecord::Schema[7.1].define do
  create_table "documentations", force: :cascade do |t|
    t.string "gem_name", null: false
    t.string "title", null: false
    t.text "content", null: false
    t.text "code_examples"
    t.vector "embedding", limit: 1536
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["gem_name"], name: "index_documentations_on_gem_name"
    t.index ["embedding"], name: "index_documentations_on_embedding", using: :hnsw, opclass: :vector_cosine_ops
  end
end
```

Key design decisions:
- `gem_name` lets us seed and query by specific gems
- `embedding` column uses pgvector with HNSW index for fast similarity search
- No separate `documentation_chunks` table - chunking demonstrated in tests/console scripts

## Search Class Interface

All searchers follow a consistent interface:
- `initialize(query)` - Constructor takes the search query
- `search` - Returns a hash with results and answer/summary

**Return values by approach:**
- TraditionalSearcher: `{results: ActiveRecord::Relation, summary: String}`
- BasicRagSearcher: `{results: ActiveRecord::Relation, answer: String}`
- AgenticRagSearcher: `{results: Array, answer: String, iterations: Integer}`
- DocumentationAgent: `{response: String, sources: Array}`

All searchers accept a `client:` parameter to inject the fake OpenAI client in tests, but default to `OpenAI::Client.new` in normal use so the code examples remain faithful to the blog post.

## Search Implementations

### TraditionalSearcher (Approach 1)
- Uses `pg_search_scope` on Documentation model with weighted fields (title: A, content: B, code_examples: C)
- Combines tsearch (prefix: true) and trigram (threshold: 0.3) matching
- Makes one mocked OpenAI chat call for summarization

### BasicRagSearcher (Approach 2)
- Generates query embedding via mocked `embeddings` API call
- Uses `nearest_neighbors` via pgvector with cosine distance
- Makes mocked `chat` call for answer generation

### AgenticRagSearcher (Approach 3)
- Uses OpenAI tools/functions API (mocked)
- Iterates up to 3 times, calling `search_docs` and `get_related` tools
- Tracks conversation history and retrieved docs
- Returns iteration count for debugging

### DocumentationAgent (Approach 4)
- Maintains session-based conversation history in Rails.cache (1 hour expiry)
- Adds external tools: `fetch_external_url`, `search_github`
- Returns response and source citations
- Trims history to last 10 messages to control context size

## Fake OpenAI Client

A deterministic mock that mimics `OpenAI::Client` behavior:

```ruby
class BlogPostVerification::FakeOpenaiClient
  attr_accessor :embeddings_response, :chat_response

  def embeddings(parameters: {})
    @embeddings_response ||= default_embedding_vector
  end

  def chat(parameters: {})
    prompt = parameters[:messages].last[:content]
    @chat_response ||= generate_contextual_answer(prompt)
  end
end
```

Features:
- Returns realistic 1536-dimensional vectors for embeddings
- Generates contextual answers based on prompt content (e.g., mentions "S3" → S3-related response)
- Allows test-level configuration via `attr_accessor`

## Test Structure

Each spec file follows a consistent pattern using RSpec and Factory Bot:

```ruby
RSpec.describe BlogPostVerification::BasicRagSearcher do
  let(:query) { "How do I upload files to S3?" }
  let(:fake_client) { BlogPostVerification::FakeOpenaiClient.new }

  before do
    create(:documentation, gem_name: "aws-sdk-s3", title: "S3 Upload", content: "...")
    allow(OpenAI::Client).to receive(:new).and_return(fake_client)
  end

  describe "#search" do
    it "returns relevant documentation" do
      results = described_class.new(query).search
      expect(results[:answer]).to include("S3")
      expect(results[:results]).to include(have_attributes(gem_name: "aws-sdk-s3"))
    end
  end
end
```

Test coverage:
- Verify database queries return expected records
- Verify OpenAI client is called with correct parameters
- Verify return structure matches expected format
- Each spec is independent and can run in any order

## Seed Data Strategy

Rake task fetches real gem metadata from rubygems.org API:

```ruby
namespace :seed do
  GEMS_TO_SEED = %w[sidekiq dotenv aws-sdk-s3 carrierwave stripe good_job faker pundit devise rails]

  desc "Fetch and seed Ruby gem documentation"
  task gem_docs: :environment do
    GEMS_TO_SEED.each do |gem_name|
      info = fetch_gem_info(gem_name)
      Documentation.create_or_find_by!(gem_name: gem_name) do |doc|
        doc.title = info["name"]
        doc.content = info["description"] || info["summary"] || ""
      end
    end
  end
end
end
```

For full README content with code examples, an optional enhancement could fetch from the gem's GitHub repo (listed in rubygems info).

## Console Script

REPL script for manual verification and exploration:

```ruby
#!/usr/bin/env ruby
# script/console.rb

require_relative "../config/environment"
require "irb"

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
end

include ConsoleHelpers

IRB.start
```

## Dependencies

**Rails gems:**
- `rails` (API mode)
- `pg` (Postgres adapter)
- `pg_search` (for Approach 1)
- `neighbor` (pgvector wrapper for Approaches 2-4)

**Testing gems:**
- `rspec-rails`
- `factory_bot_rails`
- `webmock` (optional, for any external HTTP mocking)

**OpenAI gem:**
- `openai-ruby` or `ruby-openai` (matching blog post examples)

## Extension Points

If this verification harness becomes useful beyond the blog post:

1. Add GitHub README fetching to seed task for richer content
2. Implement `documentation_chunks` table for the chunking strategy
3. Add hybrid search as a combined approach
4. Add benchmarking to measure actual latency/cost differences
5. Extract into a proper Rails engine for reuse
