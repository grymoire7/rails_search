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
