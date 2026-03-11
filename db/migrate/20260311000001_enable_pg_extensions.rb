class EnablePgExtensions < ActiveRecord::Migration[8.1]
  def change
    enable_extension "vector"
    enable_extension "pg_trgm"  # For trigram matching in pg_search
  end
end
