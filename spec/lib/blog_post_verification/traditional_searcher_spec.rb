require "rails_helper"

RSpec.describe BlogPostVerification::TraditionalSearcher, type: :searcher do
  describe "#search" do
    let(:query) { "background" }
    let(:searcher) { described_class.new(query) }

    before do
      create(:documentation, gem_name: "sidekiq", title: "Sidekiq Background Jobs", content: "Simple background processing for Ruby")
      create(:documentation, gem_name: "puma", title: "Puma Web Server", content: "A fast web server for Ruby")
    end

    it "returns pg_search results" do
      results = searcher.search

      expect(results[:results]).to be_an(ActiveRecord::Relation)
    end

    it "returns an AI-generated summary when results exist" do
      # Set a chat response to simulate successful API call
      @fake_client.chat_response = {
        choices: [{ message: { content: "Test summary" }, finish_reason: "stop" }]
      }

      results = searcher.search

      expect(results[:summary]).to eq("Test summary")
    end

    it "calls OpenAI chat API when results are found" do
      # Ensure we have at least one result
      allow(Documentation).to receive(:search_content).and_return(
        Documentation.where(gem_name: "sidekiq")
      )

      searcher.search

      expect(@fake_client).to have_received(:chat).at_least(:once)
    end

    it "handles empty results gracefully" do
      allow(Documentation).to receive(:search_content).and_return(
        Documentation.none
      )

      results = searcher.search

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

