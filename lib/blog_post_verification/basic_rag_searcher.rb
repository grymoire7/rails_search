module BlogPostVerification
  class BasicRagSearcher
    def initialize(query, client: OpenAI::Client.new)
      @query = query
      @client = client
    end

    def search
      query_embedding = generate_embedding(@query)
      results = Documentation.nearest_neighbors(:embedding, query_embedding, distance: "euclidean").to_a.first(5)

      # Convert back to a relation for consistency
      results_ids = results.map(&:id)
      results_relation = Documentation.where(id: results_ids)

      {
        results: results_relation,
        answer: generate_answer(results)
      }
    end

    private

    def generate_embedding(text)
      response = @client.embeddings(
        parameters: {
          model: "text-embedding-3-small",
          input: text
        }
      )

      response # Returns array from fake client
    end

    def generate_answer(results)
      context = results.map { |doc| "#{doc.title}\n#{doc.content}" }.join("\n\n---\n\n")

      prompt = <<~PROMPT
        Answer the user's question based only on the following documentation:

        #{context}

        Question: #{@query}

        If you cannot answer based on the provided documentation, say so clearly.
      PROMPT

      response = @client.chat(
        parameters: {
          model: "gpt-4o-mini",
          messages: [{ role: "user", content: prompt }],
          temperature: 0.3
        }
      )

      response.dig(:choices, 0, :message, :content)
    end
  end
end
