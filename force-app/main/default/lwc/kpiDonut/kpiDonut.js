import { LightningElement, api } from 'lwc';

export default class KpiDonut extends LightningElement {
  @api value = 0;
  @api total = 1;
  @api label = '';
  @api bgColor = 'background-color: #70c17b';

  get strokeOffset() {
    const percent = this.total ? (this.value / this.total) * 100 : 0;
    return 100 - percent;
  }
}