module BlogPostVerification
  class AgenticRagSearcher
    MAX_ITERATIONS = 3

    def initialize(query, client: OpenAI::Client.new)
      @query = query
      @client = client
      @conversation_history = []
      @retrieved_docs = []
    end

    def search
      initial_prompt = build_initial_prompt
      @conversation_history << { role: "user", content: initial_prompt }

      MAX_ITERATIONS.times do
        response = call_llm_with_tools

        break if response[:finish_reason] == "stop"

        handle_tool_calls(response[:tool_calls]) if response[:tool_calls]
      end

      {
        results: @retrieved_docs.uniq { |d| d.id },
        answer: @conversation_history.last[:content],
        iterations: @conversation_history.length
      }
    end

    private

    def build_initial_prompt
      <<~PROMPT
        You are a helpful assistant that searches Ruby gem documentation.

        User question: #{@query}

        You have access to these tools:
        - search_docs(query): Search documentation with a semantic query
        - get_related(doc_id): Get documents related to a specific document

        Think step by step. You can search multiple times with different queries
        to gather complete information before answering.
      PROMPT
    end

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
            name: "search_docs",
            description: "Search documentation using semantic search",
            parameters: {
              type: "object",
              properties: {
                query: {
                  type: "string",
                  description: "The search query"
                }
              },
              required: ["query"]
            }
          }
        },
        {
          type: "function",
          function: {
            name: "get_related",
            description: "Get documents related to a specific document",
            parameters: {
              type: "object",
              properties: {
                doc_id: {
                  type: "integer",
                  description: "The ID of the document"
                }
              },
              required: ["doc_id"]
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
        when "search_docs"
          search_docs(arguments["query"])
        when "get_related"
          get_related_docs(arguments["doc_id"])
        end

        @retrieved_docs.concat(result)

        {
          role: "tool",
          tool_call_id: tool_call[:id],
          content: format_docs_for_llm(result)
        }
      end

      @conversation_history.concat(results)
    end

    def search_docs(query)
      embedding = generate_embedding(query)
      Documentation.nearest_neighbors(:embedding, embedding, distance: "euclidean").to_a.first(3)
    end

    def get_related_docs(doc_id)
      doc = Documentation.find(doc_id)
      Documentation
        .nearest_neighbors(:embedding, doc.embedding, distance: "euclidean")
        .where.not(id: doc_id)
        .to_a
        .first(3)
    end

    def generate_embedding(text)
      @client.embeddings(
        parameters: {
          model: "text-embedding-3-small",
          input: text
        }
      )
    end

    def format_docs_for_llm(docs)
      docs.map do |doc|
        {
          id: doc.id,
          title: doc.title,
          content: doc.content.to_s.truncate(1000)
        }
      end.to_json
    end
  end
end
