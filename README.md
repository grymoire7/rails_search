# Rails Search AI Verification

This repository contains verified, working code examples from the blog post **[Search with AI four ways: How much AI does your Rails app really need](https://tracyatteberry.com/posts/search_four_ways)**.

## Purpose

The blog post explores four different approaches to implementing search features in Rails applications, ranging from traditional database search to fully autonomous AI agents. This repository provides a complete, tested implementation of all four approaches using:

- Rails 8.1 API mode
- PostgreSQL with pg_search and pgvector extensions
- OpenAI Ruby gem (with a fake client for testing)
- RSpec with Factory Bot for comprehensive test coverage

## The Four Approaches

| Approach | Description | When to Use |
|----------|-------------|-------------|
| **Traditional Search** | Postgres full-text search + AI summarization | Well-written docs, straightforward queries, predictable costs |
| **Basic RAG** | Vector embeddings + semantic search | Users phrase questions differently than your docs |
| **Agentic RAG** | Tool-calling AI that can search iteratively | Complex questions requiring multiple sources |
| **Documentation Agent** | Conversational agent with memory and external tools | Multi-turn conversations, external API integration |

## Project Structure

```
lib/blog_post_verification/
├── fake_openai_client.rb       # Mock OpenAI API for testing (no API key needed)
├── traditional_searcher.rb     # Approach 1: pg_search + AI summary
├── basic_rag_searcher.rb       # Approach 2: Vector embeddings
├── agentic_rag_searcher.rb     # Approach 3: Tool-calling iterative search
└── documentation_agent.rb      # Approach 4: Conversational agent with memory
```

## Setup

1. **Install dependencies:**
   ```bash
   bundle install
   ```

2. **Install PostgreSQL extensions:**
   ```bash
   rails db:create
   rails db:migrate
   ```
   *Note: Requires pgvector to be installed. See [pgvector installation guide](https://github.com/pgvector/pgvector#installation).*

3. **Seed documentation data:**
   ```bash
   rake seed:gem_docs
   rake seed:generate_embeddings
   ```

## Usage

### Running Tests

All tests use a fake OpenAI client - no API key required:

```bash
bundle exec rspec
```

### Interactive Console

Test the search approaches interactively:

```bash
script/console.rb
```

Available helper methods:
```ruby
traditional('background')    # Traditional pg_search + AI summary
rag('sidekiq')              # Vector similarity search
agentic('file')             # Tool-calling iterative search
agent('stripe')             # Conversational agent with sources
```

### Example Usage

```ruby
# Traditional search with AI summarization
searcher = BlogPostVerification::TraditionalSearcher.new("background jobs")
results = searcher.search
# => { results: [...], summary: "Sidekiq is a popular choice..." }

# Basic RAG with vector embeddings
searcher = BlogPostVerification::BasicRagSearcher.new("file uploads")
results = searcher.search
# => { results: [...], answer: "Carrierwave integrates with Rails..." }

# Agentic RAG with tool calling
searcher = BlogPostVerification::AgenticRagSearcher.new("compare sidekiq good job")
results = searcher.search
# => { results: [...], answer: "...", iterations: 4 }

# Conversational agent with memory
agent = BlogPostVerification::DocumentationAgent.new("user-session-123")
response = agent.chat("How do I process payments?")
# => { response: "The stripe gem provides...", sources: [...] }
```

## Key Implementation Details

### Hash Key Types
The `ruby-openai` gem returns hashes with **symbol keys**, not string keys. Always use:
```ruby
response.dig(:choices, 0, :message, :content)  # Correct
response.dig("choices", 0, "message", "content")  # Wrong - will return nil
```

### Dependency Injection
All searchers accept a `client:` keyword argument for testing:
```ruby
fake_client = BlogPostVerification::FakeOpenaiClient.new
searcher = BlogPostVerification::TraditionalSearcher.new("query", client: fake_client)
```

### Distance Metrics
- The blog post uses `"cosine"` distance (better for semantic similarity)
- The test implementation uses `"euclidean"` distance (simpler for deterministic fake embeddings)

## Cost Comparison (from blog post)

| Approach | Cost per 1K queries/day | Latency |
|----------|------------------------|---------|
| Traditional | ~$2/day | ~800ms |
| Basic RAG | ~$3/day | ~1.2s |
| Agentic RAG | ~$15-45/day | 3-8s |
| Full Agent | ~$100-300/day | 5-15s |

## Resources

- [Blog Post: Search with AI four ways](https://tracyatteberry.com/posts/search_four_ways)
- [Code Comparison Document](docs/blog-post-code-comparison.md)
- [Design Spec](docs/specs/2026-03-11-blog-post-code-verification-design.md)
- [Implementation Plan](docs/plans/2026-03-11-blog-post-code-verification.md)

## License

This code is provided as educational material accompanying the blog post.
