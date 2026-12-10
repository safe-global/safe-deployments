/**
 * A chain entry from DefiLlama's ChainList (`https://chainlist.org/rpcs.json`). Only the fields
 * used by the review scripts are typed.
 */
export type ChainlistEntry = {
  chainId: number;
  rpc: Array<{ url: string; tracking?: string }>;
};

/**
 * Selects the RPC URL to use when reviewing a deployment on `chainId`.
 *
 * By default, the first RPC in the chain's ChainList entry is used. A `requested` RPC URL can be
 * provided when that one does not work, but it must be one of the URLs listed for the chain, so
 * that arbitrary RPCs cannot be used for verification.
 */
export function selectRpc(chainlist: ChainlistEntry[], chainId: string, requested?: string): string {
  const chain = chainlist.find((entry) => `${entry.chainId}` === chainId);
  if (chain === undefined) {
    throw new Error(`Chain ${chainId} is not registered on DefiLlama's ChainList`);
  }

  const urls = (chain.rpc ?? []).map(({ url }) => url);
  if (requested === undefined) {
    if (urls.length === 0) {
      throw new Error(`Chain ${chainId} has no RPC listed on DefiLlama's ChainList`);
    }
    return urls[0];
  }

  if (!urls.some((url) => url === requested)) {
    throw new Error(`RPC ${requested} is not listed for chain ${chainId} on DefiLlama's ChainList`);
  }
  if (!/^https?:\/\//.test(requested)) {
    throw new Error(`RPC ${requested} must be an HTTP(S) URL`);
  }
  return requested;
}
