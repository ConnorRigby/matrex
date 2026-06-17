// use std::collections::HashMap;
use std::sync::Mutex;

use rustler::Binary;
use rustler::NifMap;
use rustler::Resource;
use rustler::ResourceArc;

use vodozemac::olm::Account;

mod atoms {
    rustler::atoms! {
        ok,
        error,
        normal,
        prekey
    }
}

#[derive(NifMap)]
pub struct IdentityKeys {
    pub ed25519: String,
    pub curve25519: String,
}

struct OlmAccountResource {
    pub account: Mutex<Account>,
}

#[rustler::resource_impl]
impl Resource for OlmAccountResource {}

struct OlmSessionResource {
    pub session: Mutex<vodozemac::olm::Session>,
}

#[rustler::resource_impl]
impl Resource for OlmSessionResource {}

struct GroupSessionResource {
    pub group_session: Mutex<vodozemac::megolm::GroupSession>,
}

#[rustler::resource_impl]
impl Resource for GroupSessionResource {}

struct InboundGroupSessionResource {
    pub inbound_group_session: Mutex<vodozemac::megolm::InboundGroupSession>,
}

#[rustler::resource_impl]
impl Resource for InboundGroupSessionResource {}

#[rustler::nif]
pub fn create_account() -> ResourceArc<OlmAccountResource> {
    let account = Account::new();
    ResourceArc::new(OlmAccountResource {
        account: Mutex::new(account),
    })
}

#[derive(NifMap)]
pub struct OneTimeKeys {
    pub created: Vec<String>,
    pub removed: Vec<String>,
}

#[rustler::nif]
pub fn generate_one_time_keys(res: ResourceArc<OlmAccountResource>, count: usize) -> OneTimeKeys {
    let mut account = res.account.lock().unwrap();

    let result = account.generate_one_time_keys(count);

    OneTimeKeys {
        created: result.created.iter().map(|k| k.to_base64()).collect(),
        removed: result.removed.iter().map(|k| k.to_base64()).collect(),
    }
}

#[rustler::nif]
pub fn identity_keys(res: ResourceArc<OlmAccountResource>) -> IdentityKeys {
    let account = res.account.lock().unwrap();
    let keys = account.identity_keys();
    IdentityKeys {
        ed25519: keys.ed25519.to_base64(),
        curve25519: keys.curve25519.to_base64(),
    }
}

#[rustler::nif]
pub fn mark_keys_as_published(res: ResourceArc<OlmAccountResource>) -> rustler::Atom {
    let mut account = res.account.lock().unwrap();
    account.mark_keys_as_published();
    atoms::ok()
}

#[rustler::nif]
pub fn sign(res: ResourceArc<OlmAccountResource>, message: Binary) -> String {
    let account = res.account.lock().unwrap();
    let signed = account.sign(message.as_slice());
    signed.to_base64()
}

#[rustler::nif]
pub fn pickle(res: ResourceArc<OlmAccountResource>) -> String {
    let account = res.account.lock().unwrap();
    let pickle = account.pickle();
    serde_json::to_string(&pickle).unwrap()
}

#[rustler::nif]
pub fn unpickle(bytes: String) -> ResourceArc<OlmAccountResource> {
    let pickle: vodozemac::olm::AccountPickle = serde_json::from_str(&bytes).unwrap();

    let account = Account::from_pickle(pickle);
    ResourceArc::new(OlmAccountResource {
        account: Mutex::new(account),
    })
}

// OLM

#[rustler::nif]
pub fn create_outbound_session(
    res: ResourceArc<OlmAccountResource>,
    public_key: String,
    one_time_key: String,
) -> ResourceArc<OlmSessionResource> {
    let account = res.account.lock().unwrap();
    let session = account
        .create_outbound_session(
            vodozemac::olm::SessionConfig::default(),
            vodozemac::Curve25519PublicKey::from_base64(public_key.as_str()).unwrap(),
            vodozemac::Curve25519PublicKey::from_base64(one_time_key.as_str()).unwrap(),
        )
        .unwrap();
    ResourceArc::new(OlmSessionResource {
        session: Mutex::new(session),
    })
}

#[rustler::nif]
pub fn create_inbound_session(
    res: ResourceArc<OlmAccountResource>,
    public_key: String,
    prev_key_message: String,
) -> (String, ResourceArc<OlmSessionResource>) {
    let mut account = res.account.lock().unwrap();
    let inbound_session = account
        .create_inbound_session(
            vodozemac::olm::SessionConfig::default(),
            vodozemac::Curve25519PublicKey::from_base64(public_key.as_str()).unwrap(),
            &vodozemac::olm::PreKeyMessage::from_base64(prev_key_message.as_str()).unwrap(),
        )
        .unwrap();

    let session_res = ResourceArc::new(OlmSessionResource {
        session: Mutex::new(inbound_session.session),
    });
    (
        String::from_utf8(inbound_session.plaintext).unwrap(),
        session_res,
    )
}

#[rustler::nif]
pub fn session_id(res: ResourceArc<OlmSessionResource>) -> String {
    let session = &res.session.lock().unwrap();
    session.session_id()
}

#[derive(NifMap)]
pub struct SessionKeys {
    identity_key: String,
    base_key: String,
    one_time_key: String,
}

#[rustler::nif]
pub fn session_keys(res: ResourceArc<OlmSessionResource>) -> SessionKeys {
    let session = &res.session.lock().unwrap();
    let keys = session.session_keys();
    SessionKeys {
        identity_key: keys.identity_key.to_base64(),
        base_key: keys.base_key.to_base64(),
        one_time_key: keys.one_time_key.to_base64(),
    }
}

#[rustler::nif]
pub fn encrypt(res: ResourceArc<OlmSessionResource>, plaintext: String) -> (usize, String) {
    let session = &mut res.session.lock().unwrap();
    let message = session.encrypt(plaintext).unwrap();
    match message {
        vodozemac::olm::OlmMessage::PreKey(msg) => (0, msg.to_base64()),
        vodozemac::olm::OlmMessage::Normal(msg) => (1, msg.to_base64()),
    }
}

#[rustler::nif]
pub fn decrypt(
    res: ResourceArc<OlmSessionResource>,
    message_type: usize,
    ciphertext: String,
) -> Vec<u8> {
    let mut session = res.session.lock().unwrap();

    let decoded = vodozemac::base64_decode(ciphertext).unwrap();
    let message = vodozemac::olm::OlmMessage::from_parts(message_type, &decoded).unwrap();
    session.decrypt(&message).unwrap().to_owned()
}

#[rustler::nif]
pub fn pickle_session(res: ResourceArc<OlmSessionResource>) -> String {
    let session = &res.session.lock().unwrap();
    let pickle = session.pickle();
    serde_json::to_string(&pickle).unwrap()
}

#[rustler::nif]
pub fn unpickle_session(bytes: String) -> ResourceArc<OlmSessionResource> {
    let pickle: vodozemac::olm::SessionPickle = serde_json::from_str(&bytes).unwrap();

    let session = vodozemac::olm::Session::from_pickle(pickle);
    ResourceArc::new(OlmSessionResource {
        session: Mutex::new(session),
    })
}

// MEGAOLM

#[rustler::nif]
pub fn create_group_session() -> ResourceArc<GroupSessionResource> {
    let group_session =
        vodozemac::megolm::GroupSession::new(vodozemac::megolm::SessionConfig::default());
    ResourceArc::new(GroupSessionResource {
        group_session: Mutex::new(group_session),
    })
}

#[rustler::nif]
pub fn group_session_id(res: ResourceArc<GroupSessionResource>) -> String {
    let group_session = res.group_session.lock().unwrap();
    group_session.session_id()
}

#[rustler::nif]
pub fn pickle_group_session(res: ResourceArc<GroupSessionResource>) -> String {
    let group_session = res.group_session.lock().unwrap();
    let pickle = group_session.pickle();
    serde_json::to_string(&pickle).unwrap()
}

#[rustler::nif]
pub fn unpickle_group_session(bytes: String) -> ResourceArc<GroupSessionResource> {
    let pickle: vodozemac::megolm::GroupSessionPickle = serde_json::from_str(&bytes).unwrap();
    let group_session = vodozemac::megolm::GroupSession::from_pickle(pickle);
    ResourceArc::new(GroupSessionResource {
        group_session: Mutex::new(group_session),
    })
}

#[rustler::nif]
pub fn create_inbound_group_session(
    session_key_string: String,
) -> ResourceArc<InboundGroupSessionResource> {
    let session_key = vodozemac::megolm::SessionKey::from_base64(&session_key_string).unwrap();
    let inbound_group_session = vodozemac::megolm::InboundGroupSession::new(
        &session_key,
        vodozemac::megolm::SessionConfig::default(),
    );
    ResourceArc::new(InboundGroupSessionResource {
        inbound_group_session: Mutex::new(inbound_group_session),
    })
}

#[rustler::nif]
pub fn inbound_group_session_id(res: ResourceArc<InboundGroupSessionResource>) -> String {
    let inbound_group_session = res.inbound_group_session.lock().unwrap();
    inbound_group_session.session_id()
}

#[derive(NifMap)]
pub struct MegOLMDecryptedMessage {
    plaintext: String,
    message_index: u32,
}

#[rustler::nif]
pub fn decrypt_inbound_group_session_message(
    res: ResourceArc<InboundGroupSessionResource>,
    ciphertext: String,
) -> MegOLMDecryptedMessage {
    let mut inbound_group_session = res.inbound_group_session.lock().unwrap();
    let megolm_message = vodozemac::megolm::MegolmMessage::from_base64(&ciphertext).unwrap();
    let decrypted = inbound_group_session
        .decrypt(&megolm_message)
        .unwrap()
        .to_owned();
    MegOLMDecryptedMessage {
        plaintext: String::from_utf8(decrypted.plaintext).unwrap(),
        message_index: decrypted.message_index,
    }
}

#[rustler::nif]
pub fn pickle_inbound_group_session(res: ResourceArc<InboundGroupSessionResource>) -> String {
    let inbound_group_session = res.inbound_group_session.lock().unwrap();
    let pickle = inbound_group_session.pickle();
    serde_json::to_string(&pickle).unwrap()
}

#[rustler::nif]
pub fn unpickle_inbound_group_session(bytes: String) -> ResourceArc<InboundGroupSessionResource> {
    let pickle: vodozemac::megolm::InboundGroupSessionPickle =
        serde_json::from_str(&bytes).unwrap();
    let inbound_group_session = vodozemac::megolm::InboundGroupSession::from_pickle(pickle);
    ResourceArc::new(InboundGroupSessionResource {
        inbound_group_session: Mutex::new(inbound_group_session),
    })
}

rustler::init!("Elixir.Vodozemac");
