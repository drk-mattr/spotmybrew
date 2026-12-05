require "test_helper"

class UserChannelTest < ActionCable::Channel::TestCase
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @beto = create_user(email: "beto@example.com", username: "beto")
    @conversation = Conversation.direct_between!(@rafa, @ana)
    stub_connection current_user: @rafa
  end

  test "se suscribe a su propio stream" do
    subscribe
    assert subscription.confirmed?
    assert_has_stream_for @rafa
  end

  test "typing llega a los demás miembros (no a quien bloqueó)" do
    subscribe
    assert_broadcast_on(UserChannel.broadcasting_for(@ana),
      { type: "typing", conversation_id: @conversation.id, user: ApiJson.user_summary(@rafa) }) do
      perform :typing, conversation_id: @conversation.id
    end
    assert_no_broadcasts(UserChannel.broadcasting_for(@rafa)) { perform :typing, conversation_id: @conversation.id }

    Block.create!(blocker: @ana, blocked: @rafa)
    assert_no_broadcasts(UserChannel.broadcasting_for(@ana)) { perform :typing, conversation_id: @conversation.id }
  end

  test "typing en una conversación ajena no hace nada" do
    other = Conversation.direct_between!(@ana, @beto)
    subscribe
    assert_no_broadcasts(UserChannel.broadcasting_for(@ana)) { perform :typing, conversation_id: other.id }
  end

  test "viewing marca la conversación abierta y unsubscribe la limpia" do
    subscribe
    perform :viewing, conversation_id: @conversation.id
    member = @conversation.members.find_by(user: @rafa)
    assert member.reload.viewing?
    perform :viewing, conversation_id: nil
    assert_not member.reload.viewing?

    perform :viewing, conversation_id: @conversation.id
    unsubscribe
    assert_nil member.reload.viewing_at
  end
end
