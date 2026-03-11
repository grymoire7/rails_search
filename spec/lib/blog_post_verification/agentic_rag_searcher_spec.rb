require "rails_helper"

RSpec.describe BlogPostVerification::AgenticRagSearcher, type: :searcher do
  describe "#search" do
    let(:query) { "Compare Sidekiq and Good Job" }
    let(:searcher) { described_class.new(query) }

    before do
      create(:documentation, :sidekiq, :with_embedding)
      create(:documentation, :good_job, :with_embedding)
      create(:documentation, :aws_sdk_s3, :with_embedding)

      # Set up chat responses for the agentic loop
      # First call: tools requested
      @fake_client.chat_response = {
        choices: [{
          message: {
            content: nil,
            tool_calls: [{ id: "call_1", function: { name: "search_docs", arguments: { query: "sidekiq" }.to_json } }]
          },
          finish_reason: "tool_calls"
        }]
      }
    end

    it "returns search results" do
      results = searcher.search

      expect(results[:results]).to be_an(Array)
    end

    it "returns an AI-generated answer" do
      # Override to return final answer
      @fake_client.chat_response = {
        choices: [{ message: { content: "Both are background job libraries." }, finish_reason: "stop" }]
      }

      results = searcher.search

      expect(results[:answer]).to be_a(String)
    end

    it "tracks iteration count" do
      # Return immediate answer
      @fake_client.chat_response = {
        choices: [{ message: { content: "Answer here." }, finish_reason: "stop" }]
      }

      results = searcher.search

      expect(results[:iterations]).to be_a(Integer)
      expect(results[:iterations]).to be >= 1
    end

    it "calls OpenAI chat with tools" do
      # Return immediate answer to avoid tool calls
      @fake_client.chat_response = {
        choices: [{ message: { content: "Answer" }, finish_reason: "stop" }]
      }

      searcher.search

      expect(@fake_client).to have_received(:chat).at_least(:once)
    end

    it "can use tools for iterative search" do
      # This test verifies the agent structure supports tool calls
      searcher = described_class.new("test")
      tool_defs = searcher.send(:tool_definitions)

      expect(tool_defs.map { |t| t.dig(:function, :name) }).to include("search_docs")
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
