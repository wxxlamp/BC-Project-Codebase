export interface CopyrightWork {
  id: string;
  title: string;
  description: string;
  owner: string;
  metadataHash: string;
  type: 'Image' | 'Music' | 'Text' | 'Video';
  licensePrice: number; // in ETH
  licenseDuration: number; // in days
  imageUrl: string;
  timestamp: number;
}

export interface License {
  id: string;
  workId: string;
  buyer: string;
  purchaseDate: number;
  expiryDate: number;
  pricePaid: number;
}

export interface Transaction {
  hash: string;
  from: string;
  to: string;
  amount: number;
  type: 'Registration' | 'Purchase' | 'Transfer';
  timestamp: number;
}

export enum UserRole {
  CREATOR = 'Creator',
  BUYER = 'Buyer',
  ADMIN = 'Admin'
}

export interface UserState {
  address: string;
  balance: number;
  role: UserRole;
  ownedWorks: string[]; // IDs
  purchasedLicenses: string[]; // IDs
}