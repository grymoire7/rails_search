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
      @fake_client.chat_response = {
        choices: [{ message: { content: "Test answer" }, finish_reason: "stop" }]
      }

      results = searcher.search

      expect(results[:answer]).to eq("Test answer")
    end

    it "calls OpenAI embeddings API for query" do
      searcher.search

      expect(@fake_client).to have_received(:embeddings).at_least(:once)
    end

    it "calls OpenAI chat API for answer generation" do
      searcher.search

      expect(@fake_client).to have_received(:chat).at_least(:once)
    end

    it "uses vector similarity search" do
      results = searcher.search

      expect(results[:results].count).to be > 0
      expect(results[:results].first).to respond_to(:embedding)
    end
  end
end
