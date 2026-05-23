/**
 * WorkflowOS AI Node: ai-classify
 * Classifies input text into one of the user-defined categories.
 * Returns: { category: string, confidence: number, reasoning: string }
 */
import OpenAI from 'openai';
import { z } from 'zod';
import { NodeConfig, ExecutionContext } from '../../types/workflow';

const client = new OpenAI({ apiKey: process.env.OPENAI_API_KEY });

const ClassifyConfigSchema = z.object({
  categories: z.array(z.string()).min(2).max(20),
  inputField: z.string().default('text'),
  model: z.enum(['gpt-4o-mini', 'gpt-4o']).default('gpt-4o-mini'),
  systemPrompt: z.string().optional(),
  confidenceThreshold: z.number().min(0).max(1).default(0.6),
});

export async function executeAiClassify(
  input: Record<string, unknown>,
  config: NodeConfig,
  _context: ExecutionContext,
): Promise<{ category: string; confidence: number; reasoning: string; belowThreshold: boolean }> {
  const cfg = ClassifyConfigSchema.parse(config);
  const text = String(input[cfg.inputField] ?? input.$trigger ?? '');

  if (!text.trim()) {
    throw new Error('ai-classify: input text is empty');
  }

  const systemPrompt = cfg.systemPrompt ??
    `You are a classification assistant. Classify the given text into exactly one of the provided categories. Return valid JSON only.`;

  const userPrompt = `Categories: ${cfg.categories.join(', ')}

Text to classify:
<text>
${text.slice(0, 8000)}
</text>

Return JSON: { "category": "<one of the categories>", "confidence": <0.0-1.0>, "reasoning": "<1-2 sentence explanation>" }`;

  const response = await client.chat.completions.create({
    model: cfg.model,
    messages: [
      { role: 'system', content: systemPrompt },
      { role: 'user', content: userPrompt },
    ],
    response_format: { type: 'json_object' },
    temperature: 0.1,
    max_tokens: 256,
  });

  const raw = response.choices[0]?.message?.content ?? '{}';
  let parsed: { category: string; confidence: number; reasoning: string };

  try {
    parsed = JSON.parse(raw);
  } catch {
    throw new Error(`ai-classify: failed to parse model response as JSON: ${raw}`);
  }

  if (!cfg.categories.includes(parsed.category)) {
    // Model returned an invalid category — default to highest-overlap match
    const best = cfg.categories.find(c =>
      c.toLowerCase().includes(parsed.category?.toLowerCase() ?? '')
    ) ?? cfg.categories[0];
    parsed.category = best;
    parsed.confidence = Math.min(parsed.confidence ?? 0.5, 0.55);
  }

  return {
    category: parsed.category,
    confidence: parsed.confidence ?? 0.5,
    reasoning: parsed.reasoning ?? '',
    belowThreshold: (parsed.confidence ?? 0.5) < cfg.confidenceThreshold,
  };
}
