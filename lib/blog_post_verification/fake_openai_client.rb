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
      return @chat_response if @chat_response

      # Check if tools are being used (agentic mode)
      has_tools = parameters[:tools] || parameters.dig(:parameters, :tools)
      conversation = parameters[:messages] || parameters.dig(:parameters, :messages) || []

      if has_tools
        generate_agentic_response(conversation)
      else
        generate_contextual_answer(extract_prompt(parameters))
      end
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
      answer = case prompt.downcase
      when /s3|upload|file/
        "To upload files to S3, you can use the aws-sdk-s3 gem with the S3Client#put_object method."
      when /background|job|sidekiq|good.job/
        "For background jobs in Ruby, Sidekiq is a popular choice that uses Redis for job queuing."
      when /stripe|payment/
        "The stripe gem provides Ruby bindings for the Stripe API. You can process payments using Stripe::PaymentIntent."
      else
        "Based on the documentation, here's what I found regarding your query."
      end

      {
        choices: [{
          message: {
            role: "assistant",
            content: answer
          },
          finish_reason: "stop"
        }],
        usage: {prompt_tokens: 100, completion_tokens: 50}
      }
    end

    def generate_agentic_response(conversation)
      # Extract the user's question from the conversation
      user_messages = conversation.select { |m| m[:role] == "user" }
      last_user_msg = user_messages.last&.dig(:content) || ""

      # Check if we just received tool results (last non-tool message is from assistant with tool_calls)
      last_assistant_msg = conversation.reverse.find { |m| m[:role] == "assistant" && m[:tool_calls] }
      has_tool_results = conversation.any? { |m| m[:role] == "tool" }

      if has_tool_results && last_assistant_msg
        # We have tool results, generate a final answer based on the query
        generate_answer_from_docs(last_user_msg)
      else
        # Make a tool call to search docs
        # We need to pass tools for detection - but we don't have them here directly
        # Use a heuristic: if conversation mentions "related", use AgenticRagSearcher tools
        tools_mentioned = conversation.any? { |m| m[:content].to_s.include?("get_related") }
        tool_name = tools_mentioned ? "search_docs" : "search_internal_docs"

        {
          choices: [{
            message: {
              role: "assistant",
              content: nil,
              tool_calls: [{
                id: "call_#{rand(1000..9999)}",
                type: "function",
                function: {
                  name: tool_name,
                  arguments: {query: last_user_msg.split.first}.to_json
                }
              }]
            },
            finish_reason: "tool_calls"
          }],
          usage: {prompt_tokens: 100, completion_tokens: 50}
        }
      end
    end

    def generate_tool_call(query, conversation, tools = nil)
      # Determine which tool to call based on available tools
      tool_name = determine_tool_name(tools, conversation)

      {
        choices: [{
          message: {
            role: "assistant",
            content: nil,
            tool_calls: [{
              id: "call_#{rand(1000..9999)}",
              type: "function",
              function: {
                name: tool_name,
                arguments: {query: query.split.first}.to_json # Use first word as query
              }
            }]
          },
          finish_reason: "tool_calls"
        }],
        usage: {prompt_tokens: 100, completion_tokens: 50}
      }
    end

    def generate_tool_call_with_tool_name(query, tool_name)
      {
        choices: [{
          message: {
            role: "assistant",
            content: nil,
            tool_calls: [{
              id: "call_#{rand(1000..9999)}",
              type: "function",
              function: {
                name: tool_name,
                arguments: {query: query}.to_json # Use full query as string
              }
            }]
          },
          finish_reason: "tool_calls"
        }],
        usage: {prompt_tokens: 100, completion_tokens: 50}
      }
    end

    def determine_tool_name(tools, conversation = nil)
      # If tools is an array, check what's available
      if tools.is_a?(Array)
        search_internal = tools.find { |t| t.dig(:function, :name) == "search_internal_docs" }
        return "search_internal_docs" if search_internal
      end

      # Fallback: check conversation for hints
      if conversation
        has_get_related = conversation.any? { |m| m[:content].to_s.include?("get_related") }
        return "search_docs" if has_get_related
      end

      # Default for DocumentationAgent
      "search_internal_docs"
    end

    def generate_answer_from_docs(query)
      # Generate an answer based on the query
      answer = case query.downcase
      when /file|upload|s3/
        "For file uploads, Carrierwave is a popular gem. It integrates with Rails and supports multiple storage options including S3."
      when /payment|stripe/
        "The stripe gem provides Ruby bindings for the Stripe API. You can process payments using Stripe::PaymentIntent."
      when /background|sidekiq|job/
        "Sidekiq is a simple, efficient background processing library for Ruby. It uses Redis for job queuing."
      else
        "I found relevant documentation in our gem collection. Let me know if you need more specific information."
      end

      {
        choices: [{
          message: {
            role: "assistant",
            content: answer
          },
          finish_reason: "stop"
        }],
        usage: {prompt_tokens: 100, completion_tokens: 50}
      }
    end
  end
end

