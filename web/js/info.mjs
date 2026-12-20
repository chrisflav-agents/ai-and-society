// Explanations behind the (i) button of every chart, and the section of the methods page each
// one links to. Kept free of DOM code so that the tests can check every link target.

export const METHODS_PAGE = "methods.html";

const BACKTEST_NOTE = "The data are US series; the two model lines are the back-test calibration and the same with a college-specific productivity trend.";

/** Charts of the scenario explorer, by the id of their container without the `chart-` prefix. */
export const CHART_INFO = {
  unemployment: {
    anchor: "unemployment",
    text: "The share of the labour force without a job: job seekers, including new entrants to the labour force, plus workers whose tasks were automated and who must retrain before they can search again (structural unemployment). The frictional rate is the rate that current hiring and separations alone would sustain; the total differs from it while the labour market adjusts to automation. Automation raises unemployment for a while; it falls back as displaced workers retrain and find jobs. Only job seekers move between skill groups, and only towards the better-paid one. The 2025 level is calibrated to US unemployment by education.",
  },
  wages: {
    anchor: "wages",
    text: "The wage of an employed worker in each skill group: routine (no bachelor's degree) and non-routine (a degree). Wages are measured in units of GDP per adult in 2025, so 0.5 means half of 2025 output per adult. Automation holds a group's wage back relative to output, while productivity growth, capital accumulation and the boost AI gives workers in the tasks they keep push it up. In the fast-AI scenario wages fall behind output during the transition, but they do not fall in absolute terms. The button switches between a linear and a logarithmic scale.",
  },
  automation: {
    anchor: "automation",
    text: "The share of each group's tasks that AI capital does, from 0 to 100%. A task is automated once AI can do it (the capability and breadth sliders) and it is cheaper than labour; firms then switch at a finite speed (the adoption slider). New labour-intensive tasks keep appearing and dilute the share, so the plotted share can fall. What never happens is that an automated task goes back to workers.",
  },
  "labour-share": {
    anchor: "labour-share",
    text: "Wages and salaries as a share of output. The rest goes to traditional capital, AI capital and the part of output firms keep from their matches with workers. It falls when automation moves tasks from workers to AI capital. In the back-test on computerisation the model's decline of the labour share is much smaller than in the data, so read this chart with care.",
  },
  gdp: {
    anchor: "gdp",
    text: "Output per adult relative to its 2025 level (2025 = 1). The button switches between a logarithmic scale, where equal vertical steps are equal growth rates and a straight line is constant growth, and a linear one. In fast scenarios growth goes far beyond historical experience; with fast AI and a substitutability of AI and labour (σ) of 0.9 it comes close to explosive growth. These paths are consequences of the assumptions, not forecasts.",
  },
  gini: {
    anchor: "gini",
    text: "Inequality of disposable income (after taxes, benefits and a basic income) between household types: capital owners, and the employed and the unemployed of each skill group. 0 means equal incomes, higher values more inequality. Incomes are equal within a type, so this is a lower bound of the true Gini coefficient, meant for comparing scenarios, not for matching survey figures.",
  },
  interest: {
    anchor: "interest-rate",
    text: "The real net return on traditional capital (its marginal product minus depreciation), in percent a year. It is the economy's natural rate, set by technology and saving: there is no central bank, and it is not a policy rate. In fast scenarios it rises to tens of percent, and to hundreds in the full-automation preset, because cheap AI makes labour and traditional capital scarce and saving is capped. Such values are a mechanical consequence of the assumptions, not forecasts.",
  },
  split: {
    anchor: "value-chain",
    text: "How the gain from AI over 2025–2075 is divided, as shares of its present value (discounted at 3% a year). The gain is net output (output minus depreciation) in the scenario minus that in the same economy without further automation and without AI making workers more productive. What is split is this gain minus the AI use lost to markups and the providers' fixed costs; it goes to workers (higher wages), compute and energy suppliers, model providers, intermediaries, the owners of firms that adopt AI, and consumers (lower prices). A share can be negative, for example when providers' fixed costs exceed their margins. The value-chain parameters are provisional.",
  },
  "split-time": {
    anchor: "value-chain",
    text: "The same parts of the gain from AI in your scenario, year by year, each as a share of that year's output. Positive parts stack upwards and negative parts downwards. Workers' part is the wage gain of the economy; it hardly responds to the value-chain sliders, because the value chain does not feed back into the economy.",
  },
};

/** Back-test charts, by the name of their series in `data/site.json`. */
export const BACKTEST_INFO = {
  "labour share (PWT)": {
    anchor: "backtest",
    text: `Change of the labour share since 1980, as a share of output (Penn World Table). ${BACKTEST_NOTE} The calibration does not target this path, and the model's decline is much smaller than in the data.`,
  },
  "college wage premium": {
    anchor: "backtest",
    text: `Mean earnings of workers with a bachelor's degree divided by those of workers without one. ${BACKTEST_NOTE} Not targeted: in the data the premium rose, while the model alone lets it fall, because the growing share of college workers outweighs the demand shift from automation. The college trend fixes this, but by construction.`,
  },
  "real wage, non-college": {
    anchor: "backtest",
    text: `Log change of the real wage of workers without a degree since 1980 (0.1 is about 10%). ${BACKTEST_NOTE} Not targeted: the model's wage grows much faster than in the data.`,
  },
  "real wage, college": {
    anchor: "backtest",
    text: `Log change of the real wage of workers with a degree since 1980 (0.1 is about 10%). ${BACKTEST_NOTE} Not targeted: without the college trend the model's wage grows too slowly, with it far too fast.`,
  },
  "unemployment rate": {
    anchor: "backtest",
    text: `The unemployment rate. ${BACKTEST_NOTE} Only its 1976–1985 average (7.5%) is targeted; from 1990 to 2015 the model's unemployment is on average about two points higher than in the data.`,
  },
  "ICT capital / output": {
    anchor: "backtest",
    text: `The stock of ICT capital (computers, communication equipment, software) relative to output. ${BACKTEST_NOTE} This is the technology input: the capability path is calibrated so that this ratio follows the data, so a good fit here is by design.`,
  },
  "output per adult": {
    anchor: "backtest",
    text: `Log change of output per adult since 1980 (0.1 is about 10%). ${BACKTEST_NOTE} Trend productivity growth is calibrated to the growth of output per worker, so this fit is largely by design.`,
  },
};

/** `{text, href}` for the info popover of a chart. */
export function chartInfo(entry) {
  return { text: entry.text, href: `${METHODS_PAGE}#${entry.anchor}` };
}
