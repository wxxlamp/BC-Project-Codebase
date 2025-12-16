// utils/eip712.ts
export const PROOF_TYPES = {
    SeedingProof: [
        { name: "torrentId", type: "uint256" },
        { name: "seeder", type: "address" },
        { name: "startTime", type: "uint256" },
        { name: "endTime", type: "uint256" },
        { name: "nonce", type: "uint256" },
    ],
};

export function buildTypedData(chainId: bigint, oracleAddress: string, proof: {
    torrentId: bigint;
    seeder: string;
    startTime: bigint;
    endTime: bigint;
    nonce: bigint;
}) {
    return {
        domain: {
            name: "SEEDER_ORACLE",
            version: "1",
            chainId,
            verifyingContract: oracleAddress,
        },
        types: PROOF_TYPES,
        primaryType: "SeedingProof",
        message: proof,
    };
}