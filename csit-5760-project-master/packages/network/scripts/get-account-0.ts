import { network } from 'hardhat';

const { ethers } = await network.connect({
  network: 'hardhatMainnet',
  chainType: 'l1',
});

console.log('Retrieving the first account from hardhatMainnet');

const signers = (await ethers.getSigners()).slice(0, 2);

for (const [index, signer] of signers.entries()) {
  console.log(`Account #${index}: ${signer.address} (${await signer.provider?.getBalance(signer.address)})`);
}

const [s1, s2] = signers;

console.log(`Sending 1 wei from account #0 (${s1!.address}) to account #1 (${s2!.address})`);
let tx = await s1!.sendTransaction({
  to: s2!.address,
  value: 1n,
});
await tx.wait();

console.log('Transaction sent successfully');
console.log(`New balance of account #0: ${await s1!.provider?.getBalance(s1!.address)}`);
console.log(`New balance of account #1: ${await s2!.provider?.getBalance(s2!.address)}`);
