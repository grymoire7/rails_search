FactoryBot.define do
  factory :documentation do
    gem_name { "example-gem" }
    title { "Example Gem Documentation" }
    content { "This is the documentation content for the example gem." }
    code_examples { "# Example code\ndo_something\nend" }

    trait :with_embedding do
      embedding { Array.new(1536) { rand(-0.1..0.1) } }
    end

    trait :sidekiq do
      gem_name { "sidekiq" }
      title { "Sidekiq: Simple, efficient background processing" }
      content { "Sidekiq is a full-featured background processing framework for Ruby." }
    end

    trait :good_job do
      gem_name { "good_job" }
      title { "GoodJob: a multithreaded Postgres-based Active Job backend" }
      content { "GoodJob is a multithreaded Postgres-based Active Job backend for Ruby on Rails." }
    end

    trait :aws_sdk_s3 do
      gem_name { "aws-sdk-s3" }
      title { "AWS SDK for Ruby - S3" }
      content { "Official AWS Ruby gem for Amazon S3. This gem provides support for Amazon S3." }
    end
  end
end
