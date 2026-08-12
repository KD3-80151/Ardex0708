import { LightningElement } from 'lwc';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import { loadScript } from 'lightning/platformResourceLoader';

export default class DmsInventoryManagement extends LightningElement {
    chartInitialized = false;
     metrics = [
        { id: 1, value: '20%', label: 'Inventory Aging' },
        { id: 2, value: '98%', label: 'Vendor Performance Metrics' },
        { id: 3, value: 'INR 20K', label: 'Dead Stock Value' },
        { id: 4, value: '12%', label: 'Stock-Out Rate' }
    ];

    renderedCallback() {
        if (this.chartInitialized) return;
        this.chartInitialized = true;

        loadScript(this, ChartJS)
            .then(() => {
                const canvas = this.template.querySelector('.gauge-canvas');
                const ctx = canvas.getContext('2d');

                const value = 95;
                const gaugeValue = value / 100;

                new window.Chart(ctx, {
                    type: 'doughnut',
                    data: {
                        labels: ['Low', 'Medium', 'High'],
                        datasets: [{
                            data: [25, 50, 25],
                            backgroundColor: ['#D4504C', '#DD7A01', '#45C65A'],
                            borderWidth: 0
                        }]
                    },
                    options: {
                        responsive: true,
                        cutout: '80%',
                        rotation: -90,
                        circumference: 180,
                        plugins: {
                            legend: { display: false },
                            tooltip: { enabled: false }
                        },
                        animation: {
                            onComplete: () => {
                                const width = canvas.width;
                                const height = canvas.height;
                                const xCenter = width / 2;
                                const yCenter = height - 25;
                                const needleLength = height / 2.2;
                                const angle = Math.PI * gaugeValue;

                                const ctxNeedle = ctx;
                                ctxNeedle.save();
                                ctxNeedle.translate(xCenter, yCenter);
                                ctxNeedle.rotate(angle - Math.PI / 2);

                                // Custom needle shape (pointed triangle)
                                ctxNeedle.beginPath();
                                ctxNeedle.moveTo(0, 0); // base center
                                ctxNeedle.lineTo(-5, -needleLength * 0.1); // left base
                                ctxNeedle.lineTo(0, -needleLength); // tip
                                ctxNeedle.lineTo(10, -needleLength * 0.1); // right base
                                ctxNeedle.closePath();
                                ctxNeedle.fillStyle = '#111';
                                ctxNeedle.fill();

                                ctxNeedle.restore();

                                // Percentage label
                                ctx.font = 'bold 16px Arial';
                                ctx.fillStyle = '#000';
                                ctx.textAlign = 'center';
                                ctx.fillText(`${value}%`, xCenter, yCenter + 35);

                                const tickAngles = [0, 0.25, 0.5, 1]; // 0%, 25, 50, 100
                                const tickLabels = ['0%', '25', '50', '100'];
                                const outerRadius = needleLength + 5;
                                const innerRadius = outerRadius - 10;

                                
                            }
                        },
                        events: []
                    }
                });
            })
            .catch(error => {
                console.error('Chart.js load error:', error);
            });
    }
}