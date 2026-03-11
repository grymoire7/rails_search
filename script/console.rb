#!/usr/bin/env ruby
# script/console.rb

require_relative "../config/environment"
require "irb"

# Use fake OpenAI client for console testing (no API key required)
$fake_client = BlogPostVerification::FakeOpenaiClient.new

# Convenience methods for the console
module ConsoleHelpers
  def traditional(query)
    BlogPostVerification::TraditionalSearcher.new(query, client: $fake_client).search
  end

  def rag(query)
    BlogPostVerification::BasicRagSearcher.new(query, client: $fake_client).search
  end

  def agentic(query)
    BlogPostVerification::AgenticRagSearcher.new(query, client: $fake_client).search
  end

  def agent(query, session_id: "test-session")
    BlogPostVerification::DocumentationAgent.new(session_id, client: $fake_client).chat(query)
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
puts "Available gems: #{list_gems.join(", ")}"
puts "\nUsing fake OpenAI client (no API calls)"
puts "\nTry:"
puts "  traditional('background')"
puts "  rag('sidekiq')"
puts "  agentic('file')"
puts "  agent('payment')"
puts "\nHint: Use single keywords for best results"
puts "\nHelper methods:"
puts "  docs_count          # Count of documentation entries"
puts "  list_gems           # List all gem names"
puts "  show_doc('gemname') # Show specific documentation"

IRB.start
