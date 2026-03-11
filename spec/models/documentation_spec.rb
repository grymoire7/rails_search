require "rails_helper"

RSpec.describe Documentation, type: :model do
  describe "validations" do
    it "requires a gem name" do
      doc = build(:documentation, gem_name: nil)
      expect(doc).not_to be_valid
      expect(doc.errors[:gem_name]).to include("can't be blank")
    end

    it "requires a title" do
      doc = build(:documentation, title: nil)
      expect(doc).not_to be_valid
      expect(doc.errors[:title]).to include("can't be blank")
    end

    it "requires content" do
      doc = build(:documentation, content: nil)
      expect(doc).not_to be_valid
      expect(doc.errors[:content]).to include("can't be blank")
    end

    it "is valid with all required fields" do
      doc = build(:documentation)
      expect(doc).to be_valid
    end
  end

  describe ".search_content (pg_search scope)" do
    before do
      create(:documentation, gem_name: "sidekiq", title: "Sidekiq Background Jobs", content: "Simple background processing for Ruby")
      create(:documentation, gem_name: "puma", title: "Puma Web Server", content: "A fast web server for Ruby")
    end

    it "finds documents by keyword in title" do
      results = Documentation.search_content("background")
      expect(results.map(&:gem_name)).to include("sidekiq")
    end

    it "finds documents by keyword in content" do
      results = Documentation.search_content("web server")
      expect(results.map(&:gem_name)).to include("puma")
    end
  end

  describe "#nearest_neighbors (vector search)" do
    let(:query_vector) { Array.new(1536) { rand(-0.1..0.1) } }

    before do
      create(:documentation, :with_embedding, gem_name: "sidekiq")
      create(:documentation, :with_embedding, gem_name: "good_job")
    end

    it "finds nearest neighbors by embedding" do
      results = Documentation.nearest_neighbors(:embedding, query_vector, distance: "euclidean").to_a
      expect(results.count).to eq(2)
    end
  end
end
