require "rails_helper"

RSpec.describe Page, type: :model do
  it "is valid with slug, title, and body" do
    expect(build(:page)).to be_valid
  end

  it "requires a slug, title, and body" do
    page = Page.new(slug: "", title: "", body: "")
    expect(page).not_to be_valid
    expect(page.errors[:slug]).to be_present
    expect(page.errors[:title]).to be_present
    expect(page.errors[:body]).to be_present
  end

  it "requires a unique slug" do
    create(:page, slug: "about")
    dup = build(:page, slug: "about")
    expect(dup).not_to be_valid
    expect(dup.errors[:slug]).to be_present
  end

  it "strips script tags from the body" do
    page = create(:page, body: '<p>hi</p><script>alert("x")</script>')
    expect(page.body).not_to include("<script")
    expect(page.body).to include("<p>hi</p>")
  end

  it "preserves safe media attributes in the body" do
    page = create(
      :page,
      body: '<p><img src="/a.png" alt="a"><video src="/v.mp4" controls></video><iframe src="https://www.youtube.com/embed/x" allowfullscreen></iframe></p>'
    )
    expect(page.body).to include('src="/a.png"')
    expect(page.body).to include('alt="a"')
    expect(page.body).to include("controls")
    expect(page.body).to include("allowfullscreen")
  end
end
