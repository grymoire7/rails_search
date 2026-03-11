class CreateDocumentations < ActiveRecord::Migration[8.1]
  def change
    create_table :documentations do |t|
      t.string :gem_name, null: false
      t.string :title, null: false
      t.text :content, null: false
      t.text :code_examples
      t.vector :embedding, limit: 1536

      t.timestamps
    end

    add_index :documentations, :gem_name
    add_index :documentations, :embedding, using: :hnsw, opclass: :vector_cosine_ops
  end
end
