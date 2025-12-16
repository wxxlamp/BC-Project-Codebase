# Torrent Management System:	

**The Torrent Management System (TMS) is a decentralized, blockchain-powered coordination layer for torrent publishing, participation, seeding rewards, and reputation scoring.It does not store file data on-chain; instead, it tracks torrent metadata, economic incentives, and contributor behavior in a transparent and tamper-resistant way.**



## 1.Role

| ROLE                 | DESCRIPTION                                                  |
| -------------------- | ------------------------------------------------------------ |
| **Seeder**           | Provides seed data (off-chain), keeps the file available for download, earns rewards and reputation points |
| **Leecher**          | Requests seed data, participates in the network, may later be promoted to a Seeder |
| **Publisher**        | Uploads seed metadata (such as magnet hash)                  |
| **System Contract ** | Records seeds, seeders, reputation scores, rewards, and historical states |



## 2.USE CASE

**1. Publish Torrent**

**Actor：**Publisher
 **Use Cases：**

- Upload Torrent Metadata
- Register Magnet Hash
- Initialize Torrent State

**2. Join Download (Become Leecher)**

**Actor：**Leecher
 **Use Cases：**

- Request to join torrent
- Confirm participation
- Transition to downloading status

**3. Become Seeder**

**Actor：**Seeder 
 **Use Cases：**

- Submit seeding proof(Under Consideration)
- Activate seeding session
- Earn reward over time

**4. Stop Seeding + Settle Rewards**

**Actor：**Seeder
 **Use Cases：**

- Stop seeding
- Reward calculation based on seeding period
- Reputation score update

**5. User Reputation System(Considering...Not sure)**

**Actor：**System Contract
 **Use Cases：**

- Add reputation
- Deduct reputation
- Query reputation

**6. Query Interfaces (For All Users)**

**Actor：**User
**Use Cases：**

- Get torrent metadata
- Get seeders / leechers for a torrent
- Get user reputation
- Get total rewards / session info



## 3.Interfaces

1. publishTorrent:
   ```
   function publishTorrent(
       string calldata magnetHash,
       string calldata title,
       uint256 fileSize
   ) external returns (uint256 torrentId);
   
   ```

   Explanation:

   ​	1.1.Invoked by **Publisher**

   ​	1.2.Register a new torrent on-chain

   ​	1.3.Return an auto-incremented **torrentId**

   ​	1.4.Initialize `seeders = 0`, `leechers = 0`

   ​	1.5.Increase the publisher’s reputation score (e.g., **+5**)

2. ```
   function joinAsLeecher(uint256 torrentId) external;
   ```

   ​	Explanation:

   ​	2.1.User joins the **download queue**

   ​	2.2.Record the **join time**

   ​	2.3.Reputation system update (initial join as a downloader does **not** change reputation)

   ​	2.4.If the user attempts to join again, then **revert**

3. ```
   function becomeSeeder(uint256 torrentId) external;
   ```

   ​	Explanation:

   ​	3.1.The user must first appear in the **leecher list**

   ​	3.2.Record the **start time** of the seeding session

   ​	3.3.Add the address to the **Seeder set**

   ​	3.4.**Identity transition:** Leecher → Seeder

   ​	3.5.Grant an initial **reputation reward of +2** for the first seeding

4. ```
   function stopSeeding(uint256 torrentId) external returns (uint256 reward);
   ```

   ​	Explanation:

   ​	4.1.Calculate seeding duration

   ​	4.2.Provide rewards based on the reward formula (pay ERC20 tokens)

   ​	4.3.Reputation score dynamically increases according to contribution value

   ​	4.4.Remove the current seeding session

   ​	4.5.Return reward amount

5. ```
   function getUserReputation(address user) external view returns (uint256);
   ```

6. ```
   function _addReputation(address user, uint256 amount) internal;
   
   ```

7. ```
   function _deductReputation(address user, uint256 amount) internal;
   
   ```

8. ```
   function getTorrentInfo(uint256 torrentId)
       external
       view
       returns (
           string memory magnetHash,
           string memory title,
           uint256 fileSize,
           address publisher,
           uint256 seeders,
           uint256 leechers
       );
   
   ```

9. ```
   function getSeeders(uint256 torrentId)
       external
       view
       returns (address[] memory);
   
   ```

10. ```
    function getLeechers(uint256 torrentId)
        external
        view
        returns (address[] memory);
    
    ```

11. ```
    function getCurrentSeedingSession(address user, uint256 torrentId)
        external
        view
        returns (uint256 startTime, bool active);
    
    ```

Total Interfaces:

```
 Torrent
- publishTorrent(magnetHash, title, fileSize)
- getTorrentInfo(torrentId)

 Participation
- joinAsLeecher(torrentId)
- becomeSeeder(torrentId)
- stopSeeding(torrentId)

 racker Queries
- getSeeders(torrentId)
- getLeechers(torrentId)
- getCurrentSeedingSession(user, torrentId)

 Reputation
- getUserReputation(user)

(Internal)
- _addReputation(user, amount)
- _deductReputation(user, amount)

```



