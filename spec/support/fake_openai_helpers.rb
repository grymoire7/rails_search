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
