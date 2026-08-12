import { LightningElement, api, track } from 'lwc';
import chartjs from '@salesforce/resourceUrl/ChartJS';
import { loadScript } from 'lightning/platformResourceLoader';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class Barchart extends LightningElement {
    @api loaderVariant = 'base';
    @api chartConfig;

    @track isChartJsInitialized;

    renderedCallback() {
        if (this.isChartJsInitialized) {
            return;
        }

        Promise.all([loadScript(this, chartjs)])
            .then(() => {
                this.isChartJsInitialized = true;

                const ctx = this.template.querySelector('canvas.barChart').getContext('2d');

                // Deep copy the config and enforce height behavior
                const config = JSON.parse(JSON.stringify(this.chartConfig));
                config.options = config.options || {};
                config.options.maintainAspectRatio = false; // ✅ Allow height control

                // Create Chart
                this.chart = new window.Chart(ctx, config);

                // Ensure canvas and container use full size of parent
                this.chart.canvas.parentNode.style.height = '100%';
                this.chart.canvas.parentNode.style.width = '100%';

                this.chart.canvas.style.height = '100%'; // ✅ Crucial
                this.chart.canvas.style.width = '100%';
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error loading ChartJS',
                        message: error.message,
                        variant: 'error',
                    })
                );
            });
    }
}