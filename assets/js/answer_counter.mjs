const AnswerCounter = {
  mounted() {
    this.updateCounts = () => {
      this.el?.querySelectorAll("[data-answer-box]").forEach((box) => {
        const input = box.querySelector("textarea");
        const counter = box.querySelector("[data-answer-count]");
        if (input && counter) counter.textContent = input.value.length;
      });
    };
    this.el?.addEventListener("input", this.updateCounts);
    this.updateCounts();
  },
  updated() {
    this.updateCounts();
  },
  destroyed() {
    this.el?.removeEventListener("input", this.updateCounts);
  }
};

export default AnswerCounter;
