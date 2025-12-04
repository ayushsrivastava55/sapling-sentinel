use crate::lightwalletd::LightwalletdClient;
use crate::persistence;
use crate::settings::Settings;
use crate::starknet::{self, RootSubmission};
use anyhow::Result;
use tokio::time::{sleep, Duration};
use tracing::{error, info};

pub async fn run(settings: Settings) -> Result<()> {
    info!("starting relayer endpoint={}", settings.lightwalletd_endpoint);
    let mut state = match settings.persistence_path.as_deref() {
        Some(path) => persistence::load(path).await?,
        None => persistence::RelayerState::default(),
    };
    let client = LightwalletdClient::new(&settings.lightwalletd_endpoint);
    loop {
        let mut updates = client
            .fetch_updates(state.last_height, settings.batch_size)
            .await?;
        updates.sort_by(|a, b| a.height.cmp(&b.height));
        if updates.is_empty() {
            sleep(Duration::from_secs(settings.poll_interval_secs)).await;
            continue;
        }

        for update in updates {
            if update.height <= state.last_height {
                continue;
            }
            let submission = RootSubmission {
                new_root: update.new_root.clone(),
                parent_root: state.last_root.clone(),
                proof_blob: update.proof_blob.clone(),
                height: update.height,
            };
            if let Err(err) = starknet::submit_root(
                &settings.starknet_rpc_url,
                &settings.contract_address,
                submission,
            )
            .await
            {
                error!(?err, "failed to submit root");
                break;
            }
            state.last_height = update.height;
            state.last_root = update.new_root.clone();
            if let Some(path) = settings.persistence_path.as_deref() {
                if let Err(err) = persistence::save(path, &state).await {
                    error!(?err, "failed to persist state");
                }
            }
        }
        sleep(Duration::from_secs(settings.poll_interval_secs)).await;
    }
}

pub async fn status(settings: Settings) -> Result<()> {
    info!("querying Starknet state");
    starknet::get_status(&settings.starknet_rpc_url, &settings.contract_address).await
}

// Additional helper conversions / mock data can live here once integration tests exist.
