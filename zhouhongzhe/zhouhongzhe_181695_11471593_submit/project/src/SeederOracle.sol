// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {TorrentManagementSystem} from "./MyToken.sol";

contract SeederOracle is Ownable, EIP712, ReentrancyGuard {
    using ECDSA for bytes32;

    struct ProofRecord {
        uint256 torrentId;
        address seeder;
        uint256 startTime;
        uint256 endTime;
        uint256 nonce;
        uint256 reward;
        address signer;
        bytes32 r;
        bytes32 s;
        uint8 v;
    }

    struct RecoveredSignature {
        address signer;
        bytes32 r;
        bytes32 s;
        uint8 v;
    }

    TorrentManagementSystem public immutable tms;

    mapping(address => bool) public authorizedSigners;
    mapping(address => uint256) private _nextNonce;
    mapping(bytes32 => bool) private _consumedDigests;
    mapping(bytes32 => ProofRecord) private _proofRecords;

    bytes32 private constant PROOF_TYPEHASH = keccak256(
        "SeedingProof(uint256 torrentId,address seeder,uint256 startTime,uint256 endTime,uint256 nonce)"
    );

    event SignerUpdated(address indexed signer, bool allowed);
    event ProofSubmitted(
        bytes32 indexed digest,
        uint256 indexed torrentId,
        address indexed seeder,
        uint256 startTime,
        uint256 endTime,
        uint256 nonce,
        uint256 reward,
        address signer
    );

    error OracleInvalidSeeder();
    error OracleInvalidWindow();
    error OracleInvalidCaller();
    error OracleNonceMismatch(uint256 provided, uint256 expected);
    error OracleDigestUsed();
    error OracleInvalidSigner(address signer);
    error OracleInactive();

    constructor(address admin, address tmsAddress, address[] memory initialSigners)
        Ownable(admin)
        EIP712("SEEDER_ORACLE", "1")
    {
        require(tmsAddress != address(0), "Oracle: invalid TMS");
        tms = TorrentManagementSystem(tmsAddress);

        uint256 length = initialSigners.length;
        for (uint256 i = 0; i < length; i++) {
            _setSigner(initialSigners[i], true);
        }
    }

    function setAuthorizedSigner(address signer, bool allowed) external onlyOwner {
        _setSigner(signer, allowed);
    }

    function nextNonce(address seeder) external view returns (uint256) {
        return _nextNonce[seeder];
    }

    function consumedDigest(bytes32 digest) external view returns (bool) {
        return _consumedDigests[digest];
    }

    function getProofRecord(bytes32 digest) external view returns (ProofRecord memory) {
        ProofRecord memory record = _proofRecords[digest];
        require(record.seeder != address(0), "Oracle: proof not found");
        return record;
    }

    function hashProof(
        uint256 torrentId,
        address seeder,
        uint256 startTime,
        uint256 endTime,
        uint256 nonce
    ) public view returns (bytes32) {
        bytes32 structHash = keccak256(abi.encode(PROOF_TYPEHASH, torrentId, seeder, startTime, endTime, nonce));
        return _hashTypedDataV4(structHash);
    }

    function submitSeedingProof(
        uint256 torrentId,
        address seeder,
        uint256 startTime,
        uint256 endTime,
        uint256 nonce,
        bytes calldata signature
    ) external nonReentrant returns (uint256 reward) {
        if (seeder == address(0)) revert OracleInvalidSeeder();
        if (msg.sender != seeder) revert OracleInvalidCaller();
        if (endTime <= startTime) revert OracleInvalidWindow();
        if (tms.oracle() != address(this)) revert OracleInactive();

        uint256 expectedNonce = _nextNonce[seeder];
        if (nonce != expectedNonce) revert OracleNonceMismatch(nonce, expectedNonce);
        _nextNonce[seeder] = expectedNonce + 1;

        bytes32 digest = hashProof(torrentId, seeder, startTime, endTime, nonce);
        if (_consumedDigests[digest]) revert OracleDigestUsed();

        RecoveredSignature memory recovered = _recoverSignature(digest, signature);
        if (!authorizedSigners[recovered.signer]) revert OracleInvalidSigner(recovered.signer);

        _consumedDigests[digest] = true;

        ProofRecord storage record = _proofRecords[digest];
        record.torrentId = torrentId;
        record.seeder = seeder;
        record.startTime = startTime;
        record.endTime = endTime;
        record.nonce = nonce;
        record.signer = recovered.signer;
        record.r = recovered.r;
        record.s = recovered.s;
        record.v = recovered.v;

        reward = tms.settleSeedingWithProof(torrentId, seeder, startTime, endTime, nonce);
        record.reward = reward;

        emit ProofSubmitted(digest, torrentId, seeder, startTime, endTime, nonce, reward, recovered.signer);
    }

    function _setSigner(address signer, bool allowed) private {
        require(signer != address(0), "Oracle: zero signer");
        authorizedSigners[signer] = allowed;
        emit SignerUpdated(signer, allowed);
    }

    function _recoverSignature(bytes32 digest, bytes calldata signature)
        private
        pure
        returns (RecoveredSignature memory recovered)
    {
        require(signature.length == 65, "Oracle: invalid signature length");
        bytes32 r;
        bytes32 s;
        uint8 v;
        assembly {
            r := calldataload(signature.offset)
            s := calldataload(add(signature.offset, 0x20))
            v := byte(0, calldataload(add(signature.offset, 0x40)))
        }
        if (v < 27) {
            v += 27;
        }
        recovered.signer = ECDSA.recover(digest, v, r, s);
        recovered.r = r;
        recovered.s = s;
        recovered.v = v;
    }
}
