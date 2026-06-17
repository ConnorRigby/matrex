defmodule Matrex.APIError do
  defstruct [:errcode, :error]

  @type errcode :: :m_forbidden | :m_unrecognized | :m_not_json | :m_unknown | :m_invalid_param
  @type t :: %__MODULE__{errcode: errcode, error: String.t()}

  def from_json(%{"errcode" => "M_FORBIDDEN", "error" => error}) do
    %__MODULE__{errcode: :m_forbidden, error: error}
  end

  def from_json(%{"errcode" => "M_UNRECOGNIZED", "error" => error}) do
    %__MODULE__{errcode: :m_unrecognized, error: error}
  end

  def from_json(%{"errcode" => "M_NOT_JSON", "error" => error}) do
    %__MODULE__{errcode: :m_not_json, error: error}
  end

  def from_json(%{"errcode" => "M_UNKNOWN", "error" => error}) do
    %__MODULE__{errcode: :m_unknown, error: error}
  end

  def from_json(%{"errcode" => "M_INVALID_PARAM", "error" => error}) do
    %__MODULE__{errcode: :m_invalid_param, error: error}
  end
end
