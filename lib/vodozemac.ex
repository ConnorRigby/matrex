defmodule Vodozemac do
  use Rustler, otp_app: :matrex, crate: "vodozemac_nif"

  ## Acount

  def create_account(), do: :erlang.nif_error(:nif_not_loaded)
  def identity_keys(_res), do: :erlang.nif_error(:nif_not_loaded)
  def generate_one_time_keys(_res, _count), do: :erlang.nif_error(:nif_not_loaded)
  def mark_keys_as_published(_res), do: :erlang.nif_error(:nif_not_loaded)
  def sign(_res, _message), do: :erlang.nif_error(:nif_not_loaded)

  def pickle(_res), do: :erlang.nif_error(:nif_not_loaded)
  def unpickle(_pickle), do: :erlang.nif_error(:nif_not_loaded)

  ## OLM

  def create_outbound_session(_res, _public_key, _one_time_key),
    do: :erlang.nif_error(:nif_not_loaded)

  def create_inbound_session(_res, _public_key, _prev_key_message),
    do: :erlang.nif_error(:nif_not_loaded)

  def session_id(_res), do: :erlang.nif_error(:nif_not_loaded)
  def session_keys(_res), do: :erlang.nif_error(:nif_not_loaded)
  def encrypt(_res, _plaintext), do: :erlang.nif_error(:nif_not_loaded)
  def decrypt(_res, _type, _ciphertext), do: :erlang.nif_error(:nif_not_loaded)
  def pickle_session(_res), do: :erlang.nif_error(:nif_not_loaded)
  def unpickle_session(_res), do: :erlang.nif_error(:nif_not_loaded)

  ## MEGOLM

  def create_group_session(), do: :erlang.nif_error(:nif_not_loaded)
  def group_session_id(_group_session), do: :erlang.nif_error(:nif_not_loaded)
  def pickle_group_session(_group_session), do: :erlang.nif_error(:nif_not_loaded)
  def unpickle_group_session(_pickle), do: :erlang.nif_error(:nif_not_loaded)

  def create_inbound_group_session(_session_key), do: :erlang.nif_error(:nif_not_loaded)
  def inbound_group_session_id(_inbound_group_session), do: :erlang.nif_error(:nif_not_loaded)

  def decrypt_inbound_group_session_message(_inbound_group_session, _ciphertext),
    do: :erlang.nif_error(:nif_not_loaded)

  def pickle_inbound_group_session(_inbound_group_session), do: :erlang.nif_error(:nif_not_loaded)
  def unpickle_inbound_group_session(_pickle), do: :erlang.nif_error(:nif_not_loaded)
end
