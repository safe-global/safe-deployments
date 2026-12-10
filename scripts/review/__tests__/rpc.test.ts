import { ChainlistEntry, selectRpc } from '../rpc';

const chainlist: ChainlistEntry[] = [
  {
    chainId: 100,
    rpc: [
      { url: 'https://rpc.gnosischain.com', tracking: 'none' },
      { url: 'https://gnosis-rpc.publicnode.com', tracking: 'none' },
      { url: 'wss://gnosis-rpc.publicnode.com', tracking: 'none' },
    ],
  },
  { chainId: 12345, rpc: [] },
];

describe('selectRpc', () => {
  it('uses the first ChainList RPC when none is requested', () => {
    expect(selectRpc(chainlist, '100')).toBe('https://rpc.gnosischain.com');
  });

  it('accepts a requested RPC that is listed for the chain', () => {
    expect(selectRpc(chainlist, '100', 'https://gnosis-rpc.publicnode.com')).toBe('https://gnosis-rpc.publicnode.com');
  });

  it('rejects a requested RPC that is not listed for the chain', () => {
    expect(() => selectRpc(chainlist, '100', 'https://evil.example.com')).toThrow(
      'RPC https://evil.example.com is not listed for chain 100 on DefiLlama',
    );
  });

  it('rejects a requested RPC that only partially matches a listed one', () => {
    expect(() => selectRpc(chainlist, '100', 'https://rpc.gnosischain.com/extra')).toThrow('is not listed');
    expect(() => selectRpc(chainlist, '100', 'https://rpc.gnosischain.co')).toThrow('is not listed');
  });

  it('rejects a listed RPC that is not HTTP(S)', () => {
    expect(() => selectRpc(chainlist, '100', 'wss://gnosis-rpc.publicnode.com')).toThrow('must be an HTTP(S) URL');
  });

  it('rejects chains that are not on ChainList', () => {
    expect(() => selectRpc(chainlist, '1')).toThrow("Chain 1 is not registered on DefiLlama's ChainList");
  });

  it('rejects chains without any ChainList RPC', () => {
    expect(() => selectRpc(chainlist, '12345')).toThrow('has no RPC');
  });
});
