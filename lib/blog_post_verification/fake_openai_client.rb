module BlogPostVerification
  class FakeOpenaiClient
    attr_accessor :embeddings_response, :chat_response

    def initialize
      @embeddings_response = nil
      @chat_response = nil
    end

    def embeddings(parameters: {})
      @embeddings_response || generate_embedding_for_input(parameters)
    end

    def chat(parameters: {})
      # If chat_response is set, return it (should be a hash)
      # If not set, generate a contextual response
      @chat_response || generate_contextual_answer(extract_prompt(parameters))
    end

    def reset
      @embeddings_response = nil
      @chat_response = nil
    end

    private

    def default_embedding_vector
      # Returns a realistic 1536-dimensional vector
      # Use a consistent seed based on the input
      generate_seeded_random_vector("")
    end

    def generate_embedding_for_input(parameters)
      # Extract input text and generate consistent embedding
      input = extract_input(parameters)

      # For semantic similarity, use keywords from the input to seed
      # Similar inputs should get similar embeddings
      keyword = input.downcase.split.first # Use first word as the key
      generate_seeded_random_vector(keyword)
    end

    def extract_input(parameters)
      # Extract the input text from embeddings parameters
      parameters[:input] || parameters.dig(:parameters, :input) || ""
    end

    def generate_seeded_random_vector(seed_string)
      # Generate a consistent 1536-dimensional vector based on the seed string
      seed = seed_string.hash.abs
      rng = Random.new(seed)
      Array.new(1536) { rng.rand(-0.1..0.1) }
    end

    def extract_prompt(parameters)
      # Extract the last user message from the parameters
      messages = parameters[:messages] || parameters.dig(:parameters, :messages) || []
      user_message = messages.find { |m| m[:role] == "user" }
      user_message&.dig(:content) || messages&.dig(-1, :content) || ""
    end

    def generate_contextual_answer(prompt)
      # Simple heuristic: return relevant-sounding text based on prompt content
      case prompt.downcase
      when /s3|upload|file/
        {
          choices: [{
            message: {content: "To upload files to S3, you can use the aws-sdk-s3 gem with the S3Client#put_object method."},
            finish_reason: "stop"
          }],
          usage: {prompt_tokens: 100, completion_tokens: 50}
        }
      when /background|job|sidekiq|good.job/
        {
          choices: [{
            message: {content: "For background jobs in Ruby, Sidekiq is a popular choice that uses Redis for job queuing."},
            finish_reason: "stop"
          }],
          usage: {prompt_tokens: 100, completion_tokens: 50}
        }
      when /stripe|payment/
        {
          choices: [{
            message: {content: "The stripe gem provides Ruby bindings for the Stripe API. You can process payments using Stripe::PaymentIntent."},
            finish_reason: "stop"
          }],
          usage: {prompt_tokens: 100, completion_tokens: 50}
        }
      else
        {
          choices: [{
            message: {content: "Based on the documentation, here's what I found regarding your query."},
            finish_reason: "stop"
          }],
          usage: {prompt_tokens: 100, completion_tokens: 50}
        }
      end
    end
  end
end
