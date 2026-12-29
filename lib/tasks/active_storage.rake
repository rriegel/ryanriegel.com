namespace :active_storage do
  desc "Analyze image blobs missing dimensions (backfills width/height metadata for CLS-free <img> sizing)"
  task analyze_missing: :environment do
    analyzed = 0
    skipped = 0
    failed = 0

    ActiveStorage::Blob.where("content_type LIKE 'image/%'").find_each do |blob|
      if blob.metadata["width"].present? && blob.metadata["height"].present?
        skipped += 1
        next
      end

      begin
        blob.analyze
        analyzed += 1
        puts "  analyzed #{blob.filename} (#{blob.metadata["width"]}x#{blob.metadata["height"]})"
      rescue => e
        failed += 1
        puts "  FAILED #{blob.filename}: #{e.class}: #{e.message}"
      end
    end

    puts "active_storage:analyze_missing — analyzed=#{analyzed} skipped=#{skipped} failed=#{failed}"
  end
end
