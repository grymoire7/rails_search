module BlogPostVerification
  class DocumentationAgent
    def initialize(session_id, client: OpenAI::Client.new)
      @session_id = session_id
      @client = client
      @conversation_history = load_conversation_history
    end

    def chat(message)
      @conversation_history << { role: "user", content: message }

      loop do
        response = call_llm_with_tools

        break if response[:finish_reason] == "stop"
        break unless response[:tool_calls]

        handle_tool_calls(response[:tool_calls])
      end

      save_conversation_history

      {
        response: @conversation_history.last[:content],
        sources: extract_sources
      }
    end

    private

    def call_llm_with_tools
      response = @client.chat(
        parameters: {
          model: "gpt-4o",
          messages: @conversation_history,
          tools: tool_definitions,
          temperature: 0.3
        }
      )

      message = response[:choices]&.first&.dig(:message) || response.dig(:choices, 0, :message)
      @conversation_history << message

      {
        finish_reason: response.dig(:choices, 0, :finish_reason),
        tool_calls: message[:tool_calls]
      }
    end

    def tool_definitions
      [
        {
          type: "function",
          function: {
            name: "search_internal_docs",
            description: "Search our Ruby gem documentation",
            parameters: {
              type: "object",
              properties: {
                query: { type: "string" }
              },
              required: ["query"]
            }
          }
        }
      ]
    end

    def handle_tool_calls(tool_calls)
      return unless tool_calls

      results = tool_calls.map do |tool_call|
        function_name = tool_call.dig(:function, :name)
        arguments = JSON.parse(tool_call.dig(:function, :arguments) || "{}")

        result = case function_name
        when "search_internal_docs"
          search_internal_docs(arguments["query"])
        end

        {
          role: "tool",
          tool_call_id: tool_call[:id],
          content: result.to_json
        }
      end

      @conversation_history.concat(results)
    end

    def search_internal_docs(query)
      embedding = generate_embedding(query)
      docs = Documentation.nearest_neighbors(:embedding, embedding, distance: "euclidean").to_a.first(5)

      docs.map { |d| { title: d.title, content: d.content.to_s.truncate(800), source: "internal", id: d.id } }
    end

    def generate_embedding(text)
      @client.embeddings(
        parameters: {
          model: "text-embedding-3-small",
          input: text
        }
      )
    end

    def load_conversation_history
      cache_key = "agent_conversation:#{@session_id}"
      JSON.parse(Rails.cache.read(cache_key) || "[]")
    rescue JSON::ParserError
      []
    end

    def save_conversation_history
      cache_key = "agent_conversation:#{@session_id}"
      # Keep last 10 messages to control context size
      trimmed_history = @conversation_history.last(10)
      Rails.cache.write(cache_key, trimmed_history.to_json, expires_in: 1.hour)
    end

    def extract_sources
      @conversation_history
        .select { |msg| msg[:role] == "tool" }
        .flat_map { |msg| JSON.parse(msg[:content] || "[]") }
        .select { |item| item.is_a?(Hash) && item["source"] }
        .uniq { |item| item["id"] || item["title"] }
    end
  end
end
