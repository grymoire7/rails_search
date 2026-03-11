module BlogPostVerification
  class TraditionalSearcher
    def initialize(query, client: OpenAI::Client.new)
      @query = query
      @client = client
    end

    def search
      results = Documentation.search_content(@query).limit(10)

      {
        results: results,
        summary: summarize_results(results)
      }
    end

    private

    def summarize_results(results)
      return nil if results.empty?

      prompt = build_summary_prompt(results)

      response = @client.chat(
        parameters: {
          model: "gpt-4o-mini",
          messages: [{ role: "user", content: prompt }],
          temperature: 0.3
        }
      )

      response.dig(:choices, 0, :message, :content)
    end

    def build_summary_prompt(results)
      <<~PROMPT
        User question: #{@query}

        Here are the top search results:
        #{format_results(results)}

        Provide a concise answer to the user's question based on these results.
        If the results don't contain relevant information, say so.
      PROMPT
    end

    def format_results(results)
      results.map.with_index do |doc, i|
        "#{i + 1}. #{doc.title}\n#{doc.content.to_s.truncate(500)}"
      end.join("\n\n")
    end
  end
end
