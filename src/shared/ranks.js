// Competitive rating (RP) -> tier/division. Ported from Ranks.lua.
// Each tier spans 300 RP split into three divisions of 100 RP. Legend is open-ended.

export const TIERS = [
  { Name: 'Bronze', Min: 0, Color: '#cd7f46', Color2: '#78421e', Icon: '◈' },
  { Name: 'Silver', Min: 300, Color: '#c8d2e1', Color2: '#6e788c', Icon: '◈' },
  { Name: 'Gold', Min: 600, Color: '#ffcd46', Color2: '#aa6e14', Icon: '✦' },
  { Name: 'Platinum', Min: 900, Color: '#5ae6d2', Color2: '#1e7882', Icon: '✦' },
  { Name: 'Diamond', Min: 1200, Color: '#78aaff', Color2: '#3c3cc8', Icon: '♦' },
  { Name: 'Master', Min: 1500, Color: '#c86eff', Color2: '#641ea0', Icon: '♛' },
  { Name: 'Legend', Min: 1800, Color: '#ff5a5a', Color2: '#ffc83c', Icon: '♛' },
];

const DIVISIONS = ['III', 'II', 'I'];

export function getRank(rating) {
  rating = Math.max(0, Math.floor(rating || 0));
  let tierIndex = 0;
  TIERS.forEach((t, i) => {
    if (rating >= t.Min) tierIndex = i;
  });
  const tier = TIERS[tierIndex];
  const info = { TierIndex: tierIndex, Tier: tier.Name, Color: tier.Color, Color2: tier.Color2, Icon: tier.Icon };
  if (tierIndex === TIERS.length - 1) {
    return { ...info, Division: null, Display: tier.Name, FloorRP: tier.Min, NextRP: null, Progress: 1 };
  }
  const div = Math.min(3, Math.max(1, Math.floor((rating - tier.Min) / 100) + 1));
  const floor = tier.Min + (div - 1) * 100;
  return {
    ...info,
    Division: DIVISIONS[div - 1],
    Display: `${tier.Name} ${DIVISIONS[div - 1]}`,
    FloorRP: floor,
    NextRP: floor + 100,
    Progress: Math.min(1, Math.max(0, (rating - floor) / 100)),
  };
}

// RP change for a finishing place (1-based). Higher tiers gain less and lose more.
export function ratingDelta(rating, place, basePerPlace) {
  const base = basePerPlace[place - 1] ?? basePerPlace[basePerPlace.length - 1];
  const tierIndex = getRank(rating).TierIndex; // 0-based here, 1-based in Lua
  if (base >= 0) return Math.max(1, Math.floor(base * (1 - tierIndex * 0.06) + 0.5));
  const mult = tierIndex === 0 ? 0.5 : 1 + tierIndex * 0.12; // Bronze loss protection
  return -Math.max(1, Math.floor(-base * mult + 0.5));
}

export function tierByName(name) {
  return TIERS.find((t) => t.Name === name);
}
