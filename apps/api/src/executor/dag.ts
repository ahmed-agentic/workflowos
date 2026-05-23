/**
 * WorkflowOS — Async DAG Execution Engine
 *
 * Executes a workflow graph by:
 * 1. Topological sort of nodes
 * 2. Detecting parallel-safe node groups
 * 3. Executing each group concurrently
 * 4. Resolving node inputs from upstream outputs via context map
 */

import { WorkflowGraph, WorkflowNode, WorkflowEdge, ExecutionContext } from '../types/workflow';
import { executeNode } from './nodes';
import { resolveTemplate } from './context';
import { RunLogger } from '../db/runLogger';

export interface ExecutionResult {
  runId: string;
  status: 'completed' | 'failed' | 'timeout';
  outputs: Record<string, unknown>;
  durationMs: number;
  stepCount: number;
  error?: string;
}

export interface StepResult {
  nodeId: string;
  nodeType: string;
  status: 'success' | 'failed' | 'skipped';
  input: unknown;
  output: unknown;
  durationMs: number;
  error?: string;
  retries: number;
}

/**
 * Topological sort (Kahn's algorithm).
 * Returns ordered list of node IDs respecting dependency order.
 * Throws if cycle detected.
 */
export function topoSort(nodes: WorkflowNode[], edges: WorkflowEdge[]): string[][] {
  const inDegree = new Map<string, number>();
  const adjacency = new Map<string, string[]>();

  for (const node of nodes) {
    inDegree.set(node.id, 0);
    adjacency.set(node.id, []);
  }

  for (const edge of edges) {
    adjacency.get(edge.source)!.push(edge.target);
    inDegree.set(edge.target, (inDegree.get(edge.target) ?? 0) + 1);
  }

  // Group nodes with same in-degree level for parallel execution
  const levels: string[][] = [];
  let queue = nodes.filter(n => inDegree.get(n.id) === 0).map(n => n.id);

  while (queue.length > 0) {
    levels.push([...queue]);
    const nextQueue: string[] = [];
    for (const nodeId of queue) {
      for (const neighbor of (adjacency.get(nodeId) ?? [])) {
        const newDegree = (inDegree.get(neighbor) ?? 0) - 1;
        inDegree.set(neighbor, newDegree);
        if (newDegree === 0) nextQueue.push(neighbor);
      }
    }
    queue = nextQueue;
  }

  const processedCount = levels.flat().length;
  if (processedCount !== nodes.length) {
    throw new Error(`Cycle detected in workflow graph. Processed ${processedCount}/${nodes.length} nodes.`);
  }

  return levels;
}

/**
 * Main DAG executor.
 * Runs topologically sorted level groups in parallel.
 * Each node resolves its inputs from the execution context.
 */
export async function executeDAG(
  graph: WorkflowGraph,
  triggerPayload: unknown,
  runId: string,
  logger: RunLogger,
  signal?: AbortSignal,
): Promise<ExecutionResult> {
  const startTime = Date.now();
  const context: ExecutionContext = {
    runId,
    triggerPayload,
    nodeOutputs: new Map(),
    variables: {},
  };

  const levels = topoSort(graph.nodes, graph.edges);
  let totalSteps = 0;

  for (const levelNodeIds of levels) {
    if (signal?.aborted) {
      throw new Error('Execution aborted by signal');
    }

    // Resolve the nodes for this level
    const levelNodes = graph.nodes.filter(n => levelNodeIds.includes(n.id));

    // Execute all nodes in this level concurrently
    const levelResults = await Promise.allSettled(
      levelNodes.map(node => executeNodeWithRetry(node, context, graph.edges, logger, signal))
    );

    for (let i = 0; i < levelResults.length; i++) {
      const result = levelResults[i];
      const node = levelNodes[i];
      totalSteps++;

      if (result.status === 'fulfilled') {
        context.nodeOutputs.set(node.id, result.value.output);
        await logger.logStep(runId, result.value);
      } else {
        const stepResult: StepResult = {
          nodeId: node.id,
          nodeType: node.type,
          status: 'failed',
          input: null,
          output: null,
          durationMs: 0,
          error: result.reason?.message ?? String(result.reason),
          retries: 0,
        };
        await logger.logStep(runId, stepResult);

        // If node is not marked continueOnFail, abort execution
        if (!node.data.continueOnFail) {
          return {
            runId,
            status: 'failed',
            outputs: Object.fromEntries(context.nodeOutputs),
            durationMs: Date.now() - startTime,
            stepCount: totalSteps,
            error: stepResult.error,
          };
        }
      }
    }
  }

  return {
    runId,
    status: 'completed',
    outputs: Object.fromEntries(context.nodeOutputs),
    durationMs: Date.now() - startTime,
    stepCount: totalSteps,
  };
}

async function executeNodeWithRetry(
  node: WorkflowNode,
  context: ExecutionContext,
  edges: WorkflowEdge[],
  logger: RunLogger,
  signal?: AbortSignal,
): Promise<StepResult> {
  const maxRetries = node.data.retries ?? 3;
  const baseBackoffMs = 1000;
  const stepStart = Date.now();
  let lastError: Error | undefined;

  // Resolve inputs from upstream node outputs
  const upstreamEdges = edges.filter(e => e.target === node.id);
  const resolvedInput = resolveInputs(node, upstreamEdges, context);

  for (let attempt = 0; attempt <= maxRetries; attempt++) {
    if (signal?.aborted) throw new Error('Aborted');

    try {
      const output = await Promise.race([
        executeNode(node.type, resolvedInput, node.data.config, context),
        new Promise<never>((_, rej) =>
          setTimeout(() => rej(new Error(`Node timeout after ${node.data.timeoutMs ?? 30000}ms`)),
            node.data.timeoutMs ?? 30000)
        ),
      ]);

      return {
        nodeId: node.id,
        nodeType: node.type,
        status: 'success',
        input: resolvedInput,
        output,
        durationMs: Date.now() - stepStart,
        retries: attempt,
      };
    } catch (err) {
      lastError = err instanceof Error ? err : new Error(String(err));
      if (attempt < maxRetries) {
        const backoff = baseBackoffMs * Math.pow(2, attempt);
        await new Promise(r => setTimeout(r, backoff));
      }
    }
  }

  throw lastError ?? new Error(`Node ${node.id} failed after ${maxRetries} retries`);
}

function resolveInputs(
  node: WorkflowNode,
  upstreamEdges: WorkflowEdge[],
  context: ExecutionContext,
): Record<string, unknown> {
  const inputs: Record<string, unknown> = {
    $trigger: context.triggerPayload,
  };

  for (const edge of upstreamEdges) {
    const sourceOutput = context.nodeOutputs.get(edge.source);
    const inputKey = edge.targetHandle ?? edge.source;
    inputs[inputKey] = sourceOutput;
  }

  return inputs;
}
