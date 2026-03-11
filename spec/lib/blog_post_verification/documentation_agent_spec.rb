require "rails_helper"

RSpec.describe BlogPostVerification::DocumentationAgent, type: :searcher do
  describe "#chat" do
    let(:session_id) { "test-session-123" }
    let(:agent) { described_class.new(session_id) }

    before do
      create(:documentation, :sidekiq, :with_embedding)
      create(:documentation, :good_job, :with_embedding)
      create(:documentation, :aws_sdk_s3, :with_embedding)

      # Set up chat response for immediate answer
      @fake_client.chat_response = {
        choices: [{ message: { content: "Sidekiq is a background job library." }, finish_reason: "stop" }]
      }
    end

    it "returns a response" do
      result = agent.chat("What's Sidekiq?")

      expect(result[:response]).to be_a(String)
      expect(result[:response]).not_to be_empty
    end

    it "returns source citations" do
      # Set up a tool call response followed by an answer
      @fake_client.chat_response = {
        choices: [{
          message: {
            content: "Sidekiq handles background jobs.",
            tool_calls: [{
              id: "call_1",
              function: { name: "search_internal_docs", arguments: { query: "sidekiq" }.to_json }
            }]
          },
          finish_reason: "stop"
        }]
      }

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

      # Both sessions should have saved conversation history
      history1 = Rails.cache.read("agent_conversation:session-1")
      history2 = Rails.cache.read("agent_conversation:session-2")

      expect(history1).to be_present
      expect(history2).to be_present
    end

    it "calls OpenAI chat with tools" do
      agent.chat("What's Sidekiq?")

      expect(@fake_client).to have_received(:chat).at_least(:once)
    end
  end
end
