// components/SubmitProof.tsx
import { useEffect, useState } from "react";
import { ethers } from "ethers";
import { buildTypedData } from "./eip712";

const oracleAbi = [
    "function nextNonce(address) view returns (uint256)",
    "function hashProof(uint256,address,uint256,uint256,uint256) view returns (bytes32)",
    "function submitSeedingProof(uint256,address,uint256,uint256,uint256,bytes) returns (uint256)",
    "function getProofRecord(bytes32) view returns (uint256,address,uint256,uint256,uint256,uint256,address,bytes32,bytes32,uint8)"
];

type ProofInputs = {
    torrentId: string;
    seeder: string;
    startTime: string;
    endTime: string;
};

export default function SubmitProof({ oracleAddress }: { oracleAddress: string }) {
    const [proofInput, setProofInput] = useState<ProofInputs>({
        torrentId: "",
        seeder: "",
        startTime: "",
        endTime: "",
    });
    const [nonce, setNonce] = useState<bigint>(0n);
    const [signature, setSignature] = useState<string>("");
    const [digest, setDigest] = useState<string>("");

    const updateNonce = async (provider?: ethers.BrowserProvider) => {
        if (!proofInput.seeder || !ethers.isAddress(proofInput.seeder)) return;
        const browserProvider = provider ?? new ethers.BrowserProvider(window.ethereum);
        const oracle = new ethers.Contract(oracleAddress, oracleAbi, browserProvider);
        const next = await oracle.nextNonce(proofInput.seeder);
        setNonce(BigInt(next));
    };

    useEffect(() => {
        void updateNonce();
    }, [proofInput.seeder]);

    const signProof = async () => {
        const provider = new ethers.BrowserProvider(window.ethereum);
        await provider.send("eth_requestAccounts", []);
        const signer = await provider.getSigner(); // tracker wallet
        const chainId = (await provider.getNetwork()).chainId;

        const proof = {
            torrentId: BigInt(proofInput.torrentId),
            seeder: proofInput.seeder,
            startTime: BigInt(proofInput.startTime),
            endTime: BigInt(proofInput.endTime),
            nonce,
        };

        const typed = buildTypedData(chainId, oracleAddress, proof);
        const sig = await signer.signTypedData(typed.domain, typed.types, typed.message);
        setSignature(sig);

        const oracle = new ethers.Contract(oracleAddress, oracleAbi, signer);
        const digestHex = await oracle.hashProof(
            proof.torrentId,
            proof.seeder,
            proof.startTime,
            proof.endTime,
            proof.nonce
        );
        setDigest(digestHex);
    };

    const submitProof = async () => {
        if (!signature) {
            alert("签名前端 tracker 账户先生成签名");
            return;
        }
        const provider = new ethers.BrowserProvider(window.ethereum);
        await provider.send("eth_requestAccounts", []);
        const signer = await provider.getSigner(); // seeder wallet; must match proofInput.seeder
        if ((await signer.getAddress()).toLowerCase() !== proofInput.seeder.toLowerCase()) {
            throw new Error("请使用种子节点 (seeder) 对应的钱包提交");
        }

        const oracle = new ethers.Contract(oracleAddress, oracleAbi, signer);
        const tx = await oracle.submitSeedingProof(
            BigInt(proofInput.torrentId),
            proofInput.seeder,
            BigInt(proofInput.startTime),
            BigInt(proofInput.endTime),
            nonce,
            signature
        );
        const receipt = await tx.wait();
        alert(`Proof submitted! tx ${receipt.hash}`);

        setSignature("");
        setDigest("");
        await updateNonce(provider);
    };

    const handleChange = (field: keyof ProofInputs) => (e: React.ChangeEvent<HTMLInputElement>) =>
        setProofInput((prev) => ({ ...prev, [field]: e.target.value }));

    return (
        <div>
            <h3>提交 Seeder 证明</h3>
            <input placeholder="torrentId" value={proofInput.torrentId} onChange={handleChange("torrentId")} />
            <input placeholder="seeder (0x…)" value={proofInput.seeder} onChange={handleChange("seeder")} />
            <input placeholder="startTime (秒)" value={proofInput.startTime} onChange={handleChange("startTime")} />
            <input placeholder="endTime (秒)" value={proofInput.endTime} onChange={handleChange("endTime")} />
            <p>当前 nonce: {nonce.toString()}</p>

            <button onClick={signProof}>Tracker 签名</button>
            <textarea readOnly value={signature} rows={3} placeholder="签名会显示在这里" />

            <button onClick={submitProof}>Seeder 提交到 Oracle</button>

            {digest && (
                <details>
                    <summary>调试信息</summary>
                    <p>Digest: {digest}</p>
                </details>
            )}
        </div>
    );
}