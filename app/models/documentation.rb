class Documentation < ApplicationRecord
  include PgSearch::Model

  validates :gem_name, presence: true
  validates :title, presence: true
  validates :content, presence: true

  # For Approach 1: Traditional full-text search
  pg_search_scope :search_content,
    against: {
      title: 'A',
      content: 'B',
      code_examples: 'C'
    },
    using: {
      tsearch: { prefix: true },
      trigram: { threshold: 0.3 }
    }

  # For Approaches 2-4: Vector similarity search
  has_neighbors :embedding
end
