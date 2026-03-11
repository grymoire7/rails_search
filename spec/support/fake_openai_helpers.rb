RSpec.configure do |config|
  # Setup fake client for all tests marked with type: :searcher
  config.before(:each, type: :searcher) do
    @fake_client = BlogPostVerification::FakeOpenaiClient.new
    allow(OpenAI::Client).to receive(:new).and_return(@fake_client)
    # Allow spying on chat and embeddings methods
    allow(@fake_client).to receive(:chat).and_call_original
    allow(@fake_client).to receive(:embeddings).and_call_original
  end

  # Reset fake client state before each searcher test
  config.prepend_before(:each, type: :searcher) do
    @fake_client&.reset if defined?(@fake_client)
  end
end

