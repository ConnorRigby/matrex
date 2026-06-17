defmodule Matrex.API.Sync.Rooms.Room do
  alias Matrex.API.Event
  alias Matrex.API.Sync.AccountData
  defstruct [:account_data, :ephemeral, :state, :summary, :timeline, :unread_notifications]

  defmodule UnreadNotifications do
    defstruct [:highlight_count, :notification_count]

    def from_response(%{
          "highlight_count" => highlight_count,
          "notification_count" => notification_count
        }) do
      %__MODULE__{
        highlight_count: highlight_count,
        notification_count: notification_count
      }
    end
  end

  def from_response(%{
        "account_data" => account_data,
        "ephemeral" => ephemeral,
        "state" => state,
        "summary" => summary,
        "timeline" => timeline,
        "unread_notifications" => unread_notifications
      }) do
    %__MODULE__{
      account_data: AccountData.from_response(account_data),
      ephemeral: events_from_response(ephemeral),
      state: events_from_response(state),
      summary: summary,
      timeline: events_from_response(timeline),
      unread_notifications: UnreadNotifications.from_response(unread_notifications)
    }
  end

  defp events_from_response(%{"events" => events}) do
    %{events: Enum.map(events, &Event.from_response/1)}
  end
end
