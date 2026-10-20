import { SyncEntityType } from './mutation.dto.js';

export interface SyncConflict {
  localId: string;
  entityType: SyncEntityType;
  baseVersion: number;
  serverVersion: number;
  serverState: any;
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
  serverTimestamp!: string;
  applied!: string[];
  conflicts!: SyncConflict[];
  deltas!: SyncDeltas;
}
