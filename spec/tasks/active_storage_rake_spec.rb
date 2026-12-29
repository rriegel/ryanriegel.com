require "rails_helper"
require "rake"

RSpec.describe "active_storage:analyze_missing" do
  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("active_storage:analyze_missing")
  end

  before do
    Rake::Task["active_storage:analyze_missing"].reenable
  end

  let!(:sized_blob) do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("bytes"),
      filename: "sized.png",
      content_type: "image/png"
    )
    blob.update!(metadata: blob.metadata.merge("width" => 100, "height" => 50))
    blob
  end

  let!(:half_sized_blob) do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("bytes"),
      filename: "half-sized.png",
      content_type: "image/png"
    )
    blob.update!(metadata: blob.metadata.merge("width" => 120))
    blob
  end

  let!(:unsized_blob) do
    ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("bytes"),
      filename: "unsized.png",
      content_type: "image/png"
    )
  end

  it "skips blobs with both dimensions and analyzes the rest" do
    allow_any_instance_of(ActiveStorage::Blob).to receive(:analyze) do |blob|
      blob.update!(metadata: blob.metadata.merge("width" => 640, "height" => 480))
    end

    expect {
      Rake::Task["active_storage:analyze_missing"].invoke
    }.to output(/analyzed unsized\.png \(640x480\)\n.*analyzed=2 skipped=1 failed=0/m).to_stdout

    expect(unsized_blob.reload.metadata).to include("width" => 640, "height" => 480)
    expect(half_sized_blob.reload.metadata).to include("width" => 640, "height" => 480)
    expect(sized_blob.reload.metadata).to include("width" => 100, "height" => 50)
  end

  it "reports blobs that fail to analyze and keeps going" do
    allow_any_instance_of(ActiveStorage::Blob).to receive(:analyze).and_raise(StandardError, "boom")

    expect {
      Rake::Task["active_storage:analyze_missing"].invoke
    }.to output(/FAILED unsized\.png: StandardError: boom\n.*analyzed=0 skipped=1 failed=2/m).to_stdout
  end
end
