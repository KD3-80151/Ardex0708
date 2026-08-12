import { LightningElement } from 'lwc';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import { loadScript } from 'lightning/platformResourceLoader';

export default class FinancialSummary extends LightningElement {
    chartInitialized = false;

    paymentTypes = ['Bank Transfer', 'Credit', 'Cash'];

    metrics = [
        { id: 1, value: '56%', label: 'Credit Utilization Rate' },
        { id: 2, value: '200K', label: 'Total Outstanding Balance' },
        { id: 3, value: '2.5 M', label: 'Cash Flow Projection' },
        { id: 4, value: '28', label: 'Average Payment Cycle' }
    ];

    renderedCallback() {
        if (this.chartInitialized) {
            return;
        }
        this.chartInitialized = true;

        loadScript(this, ChartJS)
            .then(() => {
                const ctx = this.template.querySelector('canvas').getContext('2d');
                new window.Chart(ctx, {
                    type: 'bar',
                    data: {
                        labels: this.paymentTypes,
                        datasets: [{
                            data: [65, 25, 10],
                            backgroundColor: ['#3D51FF', '#EBAB0B', '#D45780']
                        }]
                    },
                    options: {
                        plugins: {
                            legend: { display: false },
                            tooltip: {
                                callbacks: {
                                    label: context => `${context.parsed.y}%`
                                }
                            }
                        },
                        scales: {
                            y: {
                                beginAtZero: true,
                                max: 100,
                                ticks: {
                                    callback: value => `${value * 2}%`
                                },
                                title: {
                                    display: true,
                                    text: 'Sum of Payment Percentage',
                                    color: '#374151',
                                    font: {
                                        size: 14,
                                        weight: 'bold'
                                    }
                                }
                            },
                            x: {
                                title: {
                                    display: true,
                                    text: 'Payment Type',
                                    color: ' #444444',
                                    font: {
                                        size: 14,
                                        weight: 'bold'
                                    }
                                }
                            }
                        }
                    }
                });
            })
            .catch(error => {
                console.error('Error loading Chart.js', error);
            });
    }
}