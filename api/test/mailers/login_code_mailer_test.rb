require "test_helper"

class LoginCodeMailerTest < ActionMailer::TestCase
  test "manda el código en HTML y en texto" do
    mail = LoginCodeMailer.code("ana@example.com", "042719")

    assert_equal [ "ana@example.com" ], mail.to
    assert_equal "042719 es tu código de SpotMyBrew", mail.subject
    assert mail.multipart?

    html = mail.html_part.body.to_s
    text = mail.text_part.body.to_s
    assert_includes html, ">042719</td>"
    assert_includes html, "/entrar#e=ana%40example.com&amp;c=042719"
    assert_includes html, "The Brew Social Network"
    assert_includes html, %(<img src="https://spotmybrew.com/brand/logo-circle.png" width="44" height="44" alt="SpotMyBrew")
    assert_includes text, "042719"
    assert_includes text, "/entrar#e=ana%40example.com&c=042719"
  end
end
