//
//  TapInOrderMission.swift
//  RagebaitClock
//
//  A wake-up mission: the numbers 1–9 are scattered across a grid in random
//  order and must be tapped in sequence (1, 2, 3 …). A wrong tap reshuffles
//  everything and sends you back to 1.
//

import SwiftUI

struct TapInOrderMission: View {
    let onComplete: () -> Void

    private let count = 9

    @State private var numbers = Array(1...9).shuffled()
    @State private var next = 1

    var body: some View {
        VStack(spacing: 20) {
            Text("Tap them 1 → \(count) in order")
                .font(.headline)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 14) {
                ForEach(numbers, id: \.self) { number in
                    Button {
                        tap(number)
                    } label: {
                        Text("\(number)")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .background(background(for: number), in: RoundedRectangle(cornerRadius: 16))
                            .foregroundStyle(number < next ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                    .disabled(number < next)
                }
            }
            .frame(maxWidth: 340)
        }
        .padding()
    }

    private func background(for number: Int) -> Color {
        number < next ? .green : Color(.secondarySystemBackground)
    }

    private func tap(_ number: Int) {
        if number == next {
            next += 1
            if next > count {
                onComplete()
            }
        } else {
            // Wrong number — scramble and start over.
            withAnimation(.snappy(duration: 0.2)) {
                numbers.shuffle()
                next = 1
            }
        }
    }
}

#Preview {
    ZStack {
        Color.white.ignoresSafeArea()
        TapInOrderMission {}
    }
}
