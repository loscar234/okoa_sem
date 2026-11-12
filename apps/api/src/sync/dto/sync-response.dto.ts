import { SyncEntityType } from './mutation.dto.js';

export interface SyncConflict {
  localId: string;
  mutationId?: string;
  entityType: SyncEntityType;
  baseVersion: number;
  serverVersion: number;
  serverState: any;
  reason: string;
}

export interface SyncRejectedMutation {
  localId: string;
  mutationId?: string;
  entityType?: SyncEntityType;
  reason: string;
}

export interface SyncDeltas {
  tasks: any[];
  scheduleTemplates: any[];
  scheduleOccurrences: any[];
  completionRecords: any[];
  overrideRecords: any[];
  auditLogs: any[];
}

export class SyncResponseDto {
  batchId?: string;
  serverTimestamp!: string;
  applied!: string[];
  duplicates!: string[];
  conflicts!: SyncConflict[];
  rejected!: SyncRejectedMutation[];
  deltas!: SyncDeltas;
}
